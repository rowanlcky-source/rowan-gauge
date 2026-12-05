import Foundation

struct Tokens: Equatable {
  let input, output: Int
  let total: Int?
  let cache, write, reasoning: Int?
  init?(_ raw: Object?) {
    guard let raw, let input = raw["input_tokens"] as? Int,
      let output = raw["output_tokens"] as? Int, input >= 0, output >= 0
    else { return nil }
    self.input = input
    self.output = output
    cache = raw["cached_input_tokens"] as? Int
    write = raw["cache_write_input_tokens"] as? Int
    reasoning = raw["reasoning_output_tokens"] as? Int
    total = (raw["total_tokens"] as? Int).flatMap { $0 >= 0 ? $0 : nil }
  }
}
struct Sample: Equatable {
  let time: String, capacity: Int, turn: Tokens, session: Tokens
  init?(_ line: Data.SubSequence) {
    guard line.range(of: Self.marker) != nil,
      let row = (try? JSONSerialization.jsonObject(with: line)) as? Object,
      row["type"] as? String == "event_msg", let payload = row["payload"] as? Object,
      payload["type"] as? String == "token_count",
      let info = payload["info"] as? Object, let turn = Tokens(info["last_token_usage"] as? Object),
      let session = Tokens(info["total_token_usage"] as? Object)
    else { return nil }
    self.turn = turn
    self.session = session
    time = row["timestamp"] as? String ?? ""
    capacity = info["model_context_window"] as? Int ?? 0
  }
  static let marker = Data("\"token_count\"".utf8)
}

// Only small counters and selected metadata are retained.
final class UsageReader {
  private let root: URL
  private var file: URL?, offset: UInt64 = 0, pending = Data(), samples: [Sample] = []
  private var nextScan = Date.distantPast, skipFragment = false
  init(root: URL) { self.root = root }
  private var selected: UUID?
  private(set) var provider: String?, model: String?
  private(set) var usageUpdates = 0
  private(set) var recentInputs: [Int] = []
  private(set) var activity: [String: Int] = [:]
  private var countedItems = Set<String>()
  private static let activityTypes = [
    "UserMessage": "messages", "ContextCompaction": "compactions",
    "CommandExecution": "commands", "WebSearch": "searches", "McpToolCall": "tools"
  ]
  private func resetStream() {
    offset = 0
    pending = Data()
    samples = []
    skipFragment = false
    model = nil
    provider = nil
    usageUpdates = 0
    recentInputs.removeAll()
    activity.removeAll()
    countedItems.removeAll()
  }
  private func ingest(_ line: Data.SubSequence) {
    if let sample = Sample(line) {
      if (sample.session.total ?? 0) > 0, sample.session != samples.last?.session {
        usageUpdates += 1
        recentInputs.append(sample.turn.input)
        if recentInputs.count > 12 { recentInputs.removeFirst() }
      }
      if samples.last != sample { samples.append(sample) }
      if samples.count > 32 { samples.removeFirst() }
      return
    }
    let prefix = line.prefix(256)
    guard ["session_meta", "turn_context", "thread_settings_applied", "item_completed"].contains(where: {
      prefix.range(of: Data(("\"" + $0 + "\"").utf8)) != nil
    }), let row = (try? JSONSerialization.jsonObject(with: line)) as? Object,
      let payload = row["payload"] as? Object else { return }
    switch row["type"] as? String {
    case "session_meta": provider = payload["model_provider"] as? String
    case "turn_context": model = payload["model"] as? String ?? model
    case "event_msg" where payload["type"] as? String == "item_completed":
      if let selected, let thread = payload["thread_id"] as? String, UUID(uuidString: thread) != selected { return }
      guard let item = payload["item"] as? Object, let kind = item["type"] as? String else { return }
      if activity.isEmpty { activity = Dictionary(uniqueKeysWithValues: Self.activityTypes.values.map { ($0, 0) }) }
      if let key = Self.activityTypes[kind], let id = item["id"] as? String,
         !id.isEmpty, countedItems.insert(kind + ":" + id).inserted { activity[key, default: 0] += 1 }
    case "event_msg" where payload["type"] as? String == "thread_settings_applied":
      if let settings = payload["thread_settings"] as? Object {
        model = settings["model"] as? String ?? model
        provider = settings["model_provider_id"] as? String ?? provider
      }
    default: break
    }
  }
  func read(thread: UUID? = nil) -> (String, [Sample]) {
    if selected != thread {
      selected = thread
      file = nil
      resetStream()
      nextScan = .distantPast
    }
    if Date() >= nextScan && (thread == nil || file == nil) {
      let keys: [URLResourceKey] = [
        .contentModificationDateKey, .isRegularFileKey, .isSymbolicLinkKey,
      ]
      let files = FileManager.default.enumerator(
        at: root, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])
      var best: (URL, Date)?
      while let url = files?.nextObject() as? URL {
        guard url.pathExtension == "jsonl", url.lastPathComponent.hasPrefix("rollout-"),
          let info = try? url.resourceValues(forKeys: Set(keys)), info.isRegularFile == true,
          info.isSymbolicLink != true, let date = info.contentModificationDate
        else { continue }
        if let thread,
          !url.deletingPathExtension().lastPathComponent.lowercased().hasSuffix(
            "-" + thread.uuidString.lowercased())
        {
          continue
        }
        if date > (best?.1 ?? .distantPast) { best = (url, date) }
      }
      if best?.0 != file {
        file = best?.0
        resetStream()
      }
      nextScan = Date().addingTimeInterval(4)
    }
    guard let file else { return ("", []) }
    let label = String(file.deletingPathExtension().lastPathComponent.suffix(8))
    guard let handle = try? FileHandle(forReadingFrom: file) else {
      if thread != nil { self.file = nil }
      nextScan = .distantPast
      return (label, [])
    }
    defer { try? handle.close() }
    do {
      let size = try handle.seekToEnd()
      if size < offset { resetStream() }
      if size > offset { try handle.seek(toOffset: offset) }
      while size > offset {
        let length = Int(min(size - offset, 262_144))
        guard let chunk = try handle.read(upToCount: length), !chunk.isEmpty else { break }
        offset += UInt64(chunk.count)
        pending.append(chunk)
        while let end = pending.firstIndex(of: 10) {
          if !skipFragment { ingest(pending[..<end]) }
          skipFragment = false
          pending.removeSubrange(...end)
        }
        if pending.count > 1_048_576 { pending = Data(); skipFragment = true }
      }
    } catch {
      if thread != nil { self.file = nil }
      nextScan = .distantPast
      return (label, [])
    }
    return (label, samples)
  }
}
