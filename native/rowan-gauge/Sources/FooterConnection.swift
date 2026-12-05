import AppKit
import Foundation

// The child inherits anonymous pipes on descriptors 3 and 4. No listening port or socket address.
final class FooterConnection {
  private let queue = DispatchQueue(label: "net.onemux.emerald-usage", qos: .utility)
  private let process = Process(), input = Pipe(), output = Pipe()
  private let sessionsRoot: URL
  private var readers = [String: UsageReader]()
  private var buffer = Data(), sequence = 0, installed = [String: String](), firstNotice = false
  private var script = "", paused = false
  var changed: ((String) -> Void)?
  init(root: URL) { sessionsRoot = root }
  static func bundle() -> URL? {
    for folder in ["/Applications", NSHomeDirectory() + "/Applications"] {
      for name in ["Codex", "ChatGPT"] {
        let u = URL(fileURLWithPath: folder).appendingPathComponent(name + ".app")
        if let bundle = Bundle(url: u),
          bundle.bundleIdentifier == "com.openai.codex", let exe = bundle.executableURL,
          FileManager.default.isExecutableFile(atPath: exe.path)
        {
          return u
        }
      }
    }
    if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.openai.codex"),
      Bundle(url: url)?.bundleIdentifier == "com.openai.codex",
      let executable = Bundle(url: url)?.executableURL, FileManager.default.isExecutableFile(atPath: executable.path) { return url }
    return nil
  }
  private func notice(_ s: String) { DispatchQueue.main.async { self.changed?(s) } }
  func launch(bundle: URL, extraArgs: [String] = [], environment: [String: String]? = nil) throws {
    guard let binary = Bundle(url: bundle)?.executableURL,
      let ju = Bundle.main.url(forResource: "footer", withExtension: "js"),
      let cu = Bundle.main.url(forResource: "footer", withExtension: "css")
    else { throw Fault("Could not find Codex or the usage bar files.") }
    let js = try String(contentsOf: ju, encoding: .utf8)
    let css = try String(contentsOf: cu, encoding: .utf8)
    let encoded = try JSONSerialization.data(withJSONObject: css, options: [.fragmentsAllowed])
    script = js + "(" + String(decoding: encoded, as: UTF8.self) + ")"
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments =
      [
        "-c", #"exec 3<&0 4>&1 </dev/null >/dev/null; exec "$@""#, "EmeraldUsage", binary.path,
        "--remote-debugging-pipe",
      ] + extraArgs
    process.standardInput = input
    process.standardOutput = output
    process.standardError = FileHandle.nullDevice
    process.environment = environment
    process.terminationHandler = { [weak self] _ in self?.notice("Codex has quit.") }
    try process.run()
    queue.async { [weak self] in self?.run() }
  }
  var running: Bool { process.isRunning }
  func setPaused(_ yes: Bool) {
    queue.async {
      self.paused = yes
      if yes {
        for sid in self.installed.values {
          _ = try? self.evaluate("window.__emeraldUsage?.remove()", sid)
        }
        self.firstNotice = false
        self.notice("The usage bar is hidden.")
      }
    }
  }
  private func rpc(_ method: String, _ params: Object = [:], _ sid: String? = nil) throws -> Object
  {
    sequence += 1
    var req: Object = ["id": sequence, "method": method, "params": params]
    if let sid { req["sessionId"] = sid }
    var wire = try JSONSerialization.data(withJSONObject: req)
    wire.append(0)
    try input.fileHandleForWriting.write(contentsOf: wire)
    let until = Date().addingTimeInterval(5)
    while Date() < until {
      if let end = buffer.firstIndex(of: 0) {
        let message = Data(buffer[..<end])
        buffer.removeSubrange(...end)
        guard let obj = (try? JSONSerialization.jsonObject(with: message)) as? Object,
          obj["id"] as? Int == sequence
        else { continue }
        guard let result = obj["result"] as? Object else { throw Fault("The Codex window changed.") }
        return result
      }
      var fd = pollfd(
        fd: output.fileHandleForReading.fileDescriptor, events: Int16(POLLIN), revents: 0)
      if poll(&fd, 1, 250) <= 0 { continue }
      let chunk = output.fileHandleForReading.availableData
      guard !chunk.isEmpty, buffer.count < 24_000_000 else { throw Fault("The connection to Codex closed.") }
      buffer.append(chunk)
    }
    throw Fault("Codex did not respond in time.")
  }
  private func evaluate(_ code: String, _ session: String) throws -> Object {
    let r = try rpc("Runtime.evaluate", ["expression": code, "returnByValue": true], session)
    if r["exceptionDetails"] != nil { throw Fault("This window could not load the workspace.") }
    return (r["result"] as? Object)?["value"] as? Object ?? [:]
  }
  private func update(_ sid: String) throws {
    var state = try evaluate("window.__emeraldUsage?.inspect()", sid)
    if state.isEmpty { state = try evaluate(script, sid) }
    guard state["mounted"] as? Bool == true else { return }
    if !firstNotice {
      firstNotice = true
      notice("The usage bar is visible.")
    }
    guard let thread = state["thread"] as? String, let id = UUID(uuidString: thread) else { return }
    let reader = readers[sid] ?? UsageReader(root: sessionsRoot)
    readers[sid] = reader
    let (_, history) = reader.read(thread: id)
    func fields(_ t: Tokens) -> Object {
      ["input": t.input, "cache": t.cache as Any, "write": t.write as Any, "output": t.output, "total": t.total as Any, "reasoning": t.reasoning as Any]
    }
    let value: Any =
      history.last.map { s -> Object in
        [
          "time": s.time, "capacity": s.capacity, "turn": fields(s.turn),
          "session": fields(s.session),
          "model": reader.model as Any, "provider": reader.provider as Any,
          "usageUpdates": reader.usageUpdates, "recentInputs": reader.recentInputs,
          "activity": reader.activity,
        ]
      } as Any? ?? NSNull()
    let data = try JSONSerialization.data(withJSONObject: [thread, value])
    _ = try evaluate(
      "window.__emeraldUsage?.update(..." + String(decoding: data, as: UTF8.self) + ")", sid)
  }
  private func tick() {
    guard process.isRunning, !paused else { return }
    do {
      let targets = try rpc("Target.getTargets")["targetInfos"] as? [Object] ?? []
      var live = Set<String>()
      for t in targets {
        guard t["type"] as? String == "page", let raw = t["url"] as? String,
          let url = URL(string: raw), url.scheme == "app", ["-", "codex"].contains(url.host ?? ""),
          url.path == "/index.html", url.query == nil, let id = t["targetId"] as? String
        else { continue }
        live.insert(id)
        do {
          if installed[id] == nil {
            installed[id] =
              try rpc("Target.attachToTarget", ["targetId": id, "flatten": true])["sessionId"]
              as? String
          }
          if let sid = installed[id] { try update(sid) }
        } catch {
          if let sid = installed.removeValue(forKey: id) {
            readers.removeValue(forKey: sid)
            _ = try? rpc("Target.detachFromTarget", ["sessionId": sid])
          }
        }
      }
      installed = installed.filter { live.contains($0.key) }
      let sessions = Set(installed.values)
      readers = readers.filter { sessions.contains($0.key) }
    } catch { if process.isRunning { notice("Reconnecting to the Codex window…") } }
  }
  private func run() {
    tick()
    if process.isRunning { queue.asyncAfter(deadline: .now() + 1) { [weak self] in self?.run() } }
  }
}
