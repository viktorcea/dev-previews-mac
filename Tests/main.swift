import SwiftUI

let input = FileHandle.standardInput.readDataToEndOfFile()
let rows = try JSONDecoder().decode([ManagedPreview].self, from: input)
var mobile = [MobilePreview]()
for row in rows {
    let preview = DevPreview(port: row.port, name: row.name, isListening: row.loaded,
                             urls: [URL(string: "https://test.ts.net:\(row.port)/")!], managed: row)
    let expected = HostingProvider(rawValue: row.name)
    let provider = preview.liveURL.map(preview.provider)
    precondition(provider == expected)
    let icon = provider.map(PreviewLinkIcon.live) ?? .copy
    let renderer = ImageRenderer(content: icon)
    renderer.scale = 4
    precondition(renderer.cgImage != nil)
    if row.loaded {
        let item = MobilePreview(preview)!
        precondition(item.hostingProvider == expected)
        mobile.append(item)
    } else {
        precondition(MobilePreview(preview) == nil)
    }
}
FileHandle.standardOutput.write(try JSONEncoder().encode(mobile))

// Legacy status reports and malformed backup metadata must not hide previews.
let original = ["null", "", "", String(decoding: input, as: UTF8.self)]
func report(_ parts: [String]) throws -> PreviewSnapshot {
    try PreviewSnapshot(output: parts.joined(separator: "\u{1e}"), names: [:])
}
let legacy = try report(original)
precondition(legacy.backup == nil && legacy.previews.count == rows.count)
let invalid = try report(original + ["invalid"])
precondition(invalid.backup?.state == .unavailable && invalid.previews.count == rows.count)
for state in ["verified", "pending", "waiting", "changed", "failed", "missing", "overdue", "unavailable"] {
    let snapshot = try report(original + [#"{"state":"\#(state)","timestamp":1700000000,"count":4}"#])
    precondition(snapshot.backup?.state.rawValue == state)
    precondition(snapshot.backup?.summary?.contains("4 projects") == true)
}

// Mobile listings require explicit opt-in, a running listener and a private route.
let inputRows = try JSONSerialization.jsonObject(with: input) as! [[String: Any]]
let serve = #"{"TCP":{"5000":{"HTTPS":true}},"Web":{"studio.example.ts.net:5000":{"Handlers":{"/":{"Proxy":"http://127.0.0.1:5000"}}}},"AllowFunnel":{"studio.example.ts.net:5000":false}}"#
for (optIn, funnel, expected) in [(true, false, 1), (false, false, 0), (true, true, 0)] {
    var row = inputRows[0]
    if !optIn { row.removeValue(forKey: "mobile") }
    let json = try JSONSerialization.data(withJSONObject: [row])
    let config = funnel ? serve.replacingOccurrences(of: "false", with: "true") : serve
    let result = try report([config, "p42\ncnode\nn127.0.0.1:5000", "", String(decoding: json, as: UTF8.self)])
    precondition(result.previews.compactMap(MobilePreview.init).count == expected)
}
precondition(!StatusClient.isValidTarget("-option@example"))
precondition(!StatusClient.isValidTarget("user@example\n"))
precondition(StatusClient.isValidTarget("user@host.example"))

let share = URL(string: "smb://studio.example/Design%20Team")!
precondition(ProjectFolder.matches(URL(string: "smb://user@STUDIO.example./design%20team/")!, share: share))
precondition(!ProjectFolder.matches(URL(string: "smb://studio.example/Other")!, share: share))
precondition(!ProjectFolder.matches(URL(string: "smb://other.example/Design%20Team")!, share: share))
precondition(ProjectFolder(directory: nil, sharedPath: ["Team", ".."], remoteHost: "studio.example") == nil)
for owned in [true, false] {
    var row = inputRows[0]
    row["holdingPort"] = true
    row["ownsPort"] = owned
    let json = try JSONSerialization.data(withJSONObject: [row])
    let local = try report(["null", "p42\ncnode\nn127.0.0.1:5000", "", String(decoding: json, as: UTF8.self)]).previews[0]
    precondition(local.openURL(isLocal: true)?.absoluteString == (owned ? "http://127.0.0.1:5000/" : nil))
    precondition(local.openURL(isLocal: false) == nil && MobilePreview(local) == nil)
    let routed = try report([serve, "p42\ncnode\nn127.0.0.1:5000", "", String(decoding: json, as: UTF8.self)])
    precondition(routed.previews.compactMap(MobilePreview.init).count == (owned ? 1 : 0))
}
