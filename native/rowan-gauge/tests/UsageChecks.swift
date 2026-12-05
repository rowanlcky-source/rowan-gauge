import Foundation

typealias Object = [String: Any]

@main struct UsageChecks {
  static func main() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let file = root.appendingPathComponent("rollout-test-12345678.jsonl")
    let emptyReader = UsageReader(root: root)
    precondition(emptyReader.read().1.isEmpty)
    let usage = [
      "input_tokens": 75, "cached_input_tokens": 20, "output_tokens": 25,
      "reasoning_output_tokens": 3, "total_tokens": 100,
    ]
    precondition(Tokens(["input_tokens": 75, "output_tokens": 25])?.total == nil)
    let row: Object = [
      "type": "event_msg", "timestamp": "2026-11-01T11:12:13Z",
      "payload": [
        "type": "token_count",
        "info": [
          "model_context_window": 200, "last_token_usage": usage, "total_token_usage": usage,
        ],
      ],
    ]
    var data = try JSONSerialization.data(withJSONObject: row)
    data.append(10)
    let split = data.count / 2
    try data.prefix(split).write(to: file)
    let reader = UsageReader(root: root)
    precondition(reader.read().1.isEmpty)
    let handle = try FileHandle(forWritingTo: file)
    _ = try handle.seekToEnd()
    try handle.write(contentsOf: data.suffix(from: split))
    try handle.close()
    let (id, rows) = reader.read()
    precondition(
      id == "12345678" && rows.count == 1 && rows[0].turn.total == 100 && rows[0].capacity == 200
        && rows[0].session.reasoning == 3)
    precondition(reader.read().1 == rows)
    try Data("{}\n".utf8).write(to: file)
    precondition(reader.read().1.isEmpty)
    let a = UUID(), b = UUID()
    let fileA = root.appendingPathComponent("rollout-day-" + a.uuidString.lowercased() + ".jsonl")
    let fileB = root.appendingPathComponent("rollout-day-" + b.uuidString.lowercased() + ".jsonl")
    try data.write(to: fileA)
    try Data("{}\n".utf8).write(to: fileB)
    precondition(reader.read(thread: a).1.count == 1)
    precondition(reader.read(thread: b).1.isEmpty)
    precondition(reader.read(thread: UUID()).1.isEmpty)
    precondition(reader.read(thread: a).1.last?.turn.total == 100)
    precondition(reader.read(thread: a).1.last?.session.write == nil)
    let large = UUID(), target = root.appendingPathComponent("rollout-day-" + large.uuidString.lowercased() + ".jsonl")
    var fixture = Data(#"{"type":"session_meta","payload":{"model_provider":"test-route"}}"#.utf8)
    fixture.append(10)
    fixture.append(Data(repeating: 32, count: 8_388_608))
    fixture.append(10)
    fixture.append(Data(#"{"type":"turn_context","payload":{"model":"test-model"}}"#.utf8)); fixture.append(10)
    let command = Data(#"{"type":"event_msg","payload":{"type":"item_completed","item":{"type":"CommandExecution","id":"cmd-1"}}}"#.utf8)
    fixture.append(command); fixture.append(10); fixture.append(command); fixture.append(10)
    fixture.append(data); fixture.append(data)
    try fixture.write(to: target)
    _ = reader.read(thread: large)
    precondition(reader.model == "test-model" && reader.provider == "test-route" && reader.usageUpdates == 1)
    precondition(reader.recentInputs == [75] && reader.activity["commands"] == 1)
    _ = reader.read(thread: b)
    precondition(reader.recentInputs.isEmpty && reader.activity.isEmpty)
    precondition(reader.model == nil && reader.provider == nil && reader.usageUpdates == 0)
    print(
      "Usage checks passed: empty, partial line, append, deduplication, truncation, nested counts, remaining capacity."
    )
  }
}
