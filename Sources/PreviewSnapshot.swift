import Foundation

enum HostingProvider: String, Encodable, Sendable {
    case vercel, netlify, other

    init(_ value: String?, url: URL) {
        if let key = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !key.isEmpty {
            self = HostingProvider(rawValue: key) ?? .other
            return
        }
        let host = url.host?.lowercased() ?? ""
        if host.hasSuffix(".vercel.app") { self = .vercel }
        else if host.hasSuffix(".netlify.app") { self = .netlify }
        else { self = .other }
    }
}

struct ManagedPreview: Decodable, Sendable {
    let port: Int
    let name: String
    let liveURL: String?
    let hostingProvider: String?
    let directory: String?
    let sharedPath: [String]?
    let mobile: Bool?
    let enabled: Bool
    let loaded: Bool
    let holdingPort: Bool
    let ownsPort: Bool
    let waitingForStorage: Bool

    var conflictingListener: Bool { holdingPort && !ownsPort }

    func allows(_ action: PreviewAction) -> Bool {
        switch action {
        case .start: !conflictingListener && !loaded && !ownsPort
        case .stop: enabled || loaded
        case .restart: !conflictingListener && (enabled || loaded)
        }
    }
}

struct DevPreview: Identifiable, Sendable {
    let port: Int
    let name: String
    let isListening: Bool
    let urls: [URL]
    let managed: ManagedPreview?

    var id: Int { port }

    func openURL(isLocal: Bool) -> URL? {
        if let route = urls.first { return route }
        guard isLocal, isListening, managed?.ownsPort == true else { return nil }
        return URL(string: "http://127.0.0.1:\(port)/")
    }

    func provider(for url: URL) -> HostingProvider {
        HostingProvider(managed?.hostingProvider, url: url)
    }

    var liveURL: URL? {
        guard let value = managed?.liveURL,
              let components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil else { return nil }
        return components.url
    }
}

struct MobilePreview: Encodable {
    let name: String
    let privateURL: URL
    let liveURL: URL?
    let hostingProvider: HostingProvider?

    init?(_ preview: DevPreview) {
        guard preview.managed?.mobile == true, preview.isListening,
              preview.managed?.conflictingListener == false, let url = preview.urls.first else { return nil }
        name = preview.name
        privateURL = url
        liveURL = preview.liveURL
        hostingProvider = liveURL.map(preview.provider)
    }
}

struct BackupStatus: Decodable, Sendable {
    enum State: String, Decodable, Sendable {
        case verified, pending, waiting, changed, failed, missing, overdue, unavailable
    }

    let state: State
    let timestamp: TimeInterval?
    let count: Int?

    var title: String {
        switch state {
        case .verified: "Backup verified"
        case .pending: "Verification pending"
        case .waiting: "Awaiting first backup"
        case .changed: "Backup pending"
        case .failed: "Backup failed"
        case .missing: "Backup file missing"
        case .overdue: "Backup check overdue"
        case .unavailable: "Backup status unavailable"
        }
    }

    var detail: String {
        switch state {
        case .verified: "Verified on the recovery Mac"
        case .pending: "Waiting for the recovery Mac to verify the snapshot"
        case .waiting: "No snapshot has been recorded yet"
        case .changed: "The registry changed since the last backup"
        case .failed: "Check the host’s registry backup log"
        case .missing: "The latest snapshot is missing from iCloud Drive"
        case .overdue: "No successful backup check in over two hours"
        case .unavailable: "Could not read the host’s backup status"
        }
    }

    var summary: String? {
        guard let timestamp, let count else { return nil }
        let date = Date(timeIntervalSince1970: timestamp)
        let formatter = DateFormatter()
        formatter.doesRelativeDateFormatting = true
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        let projects = count == 1 ? "1 project" : "\(count) projects"
        return "\(formatter.string(from: date)) · \(projects)"
    }
}

struct PreviewSnapshot: Sendable {
    // Reserved loopback backend for the mobile index on the preview host.
    private static let indexPort = 4385

    let previews: [DevPreview]
    let indexURL: URL?
    let backup: BackupStatus?

    init(output: String, names: [String: String]) throws {
        let sections = output.components(separatedBy: "\u{1e}")
        guard (3...5).contains(sections.count) else { throw StatusError.invalidOutput }

        let report = sections.count == 5 ? sections[4].trimmingCharacters(in: .whitespacesAndNewlines) : ""
        backup = report.isEmpty ? nil : (try? JSONDecoder().decode(BackupStatus.self, from: Data(report.utf8)))
            ?? BackupStatus(state: .unavailable, timestamp: nil, count: nil)
        let managedRows = sections.count >= 4
            ? (try? JSONDecoder().decode([ManagedPreview].self, from: Data(sections[3].utf8))) ?? []
            : []
        let managedByPort = Dictionary(managedRows.map { ($0.port, $0) }, uniquingKeysWith: { first, _ in first })
        let config = try JSONDecoder().decode(ServeConfig?.self, from: Data(sections[0].utf8))
        let workingDirectories = Self.workingDirectories(in: sections[2])
        let listeners = Self.listeners(in: sections[1])
        var routesByPort: [Int: [URL]] = [:]
        var indexURL: URL?

        for (authority, webServer) in config?.web ?? [:] {
            guard config?.allowFunnel?[authority] != true,
                  let endpoint = URLComponents(string: "https://\(authority)"),
                  let host = endpoint.host, host.hasSuffix(".ts.net"),
                  let port = endpoint.port, config?.tcp?[String(port)]?.https == true else { continue }

            for (path, handler) in webServer.handlers {
                guard let proxy = handler.proxy.flatMap(URLComponents.init(string:)),
                      proxy.scheme == "http",
                      proxy.host == "127.0.0.1" || proxy.host == "localhost",
                      let backendPort = proxy.port else { continue }
                var link = URLComponents()
                link.scheme = "https"
                link.host = host
                link.port = port == 443 ? nil : port
                link.path = path
                guard let url = link.url else { continue }
                if backendPort == Self.indexPort, port == 443, path == "/" {
                    indexURL = url
                } else {
                    routesByPort[backendPort, default: []].append(url)
                }
            }
        }

        self.indexURL = indexURL
        let running = Dictionary(grouping: listeners, by: \.port)
        let localDevPorts = listeners.filter(\.isLocalDevelopment).map(\.port)
        let ports = Set(routesByPort.keys).union(localDevPorts).union(managedByPort.keys)

        let visiblePorts = indexURL == nil ? ports : ports.subtracting([Self.indexPort])
        previews = visiblePorts.sorted().map { port in
            let listener = running[port]?.first
            let directory = listener.flatMap { workingDirectories[$0.pid] }
            let managed = managedByPort[port]
            let name = managed?.name ?? names[String(port)] ?? directory.map {
                URL(fileURLWithPath: $0).lastPathComponent
            } ?? "Port \(port)"
            let urls = Set(routesByPort[port] ?? []).sorted { first, second in
                if (first.port == port) != (second.port == port) {
                    return first.port == port
                }
                return first.absoluteString < second.absoluteString
            }
            return DevPreview(port: port, name: name, isListening: listener != nil, urls: urls, managed: managed)
        }
    }

    private struct Listener {
        let pid: Int
        let command: String
        let port: Int
        let isLoopback: Bool

        var isLocalDevelopment: Bool {
            isLoopback && ["node", "vite", "bun", "deno", "python", "python3", "ruby"].contains(command)
        }
    }

    private static func listeners(in output: String) -> [Listener] {
        var listeners: [Listener] = []
        var pid: Int?
        var command = ""

        for line in output.split(whereSeparator: \.isNewline) {
            let value = line.dropFirst()
            switch line.first {
            case "p":
                pid = Int(value)
                command = ""
            case "c":
                command = String(value)
            case "n":
                let address = value.split(separator: ":", maxSplits: 1)
                guard address.count == 2,
                      address[0] == "127.0.0.1" || address[0] == "*",
                      let pid, let port = Int(address[1]) else { continue }
                listeners.append(Listener(pid: pid, command: command, port: port,
                                          isLoopback: address[0] == "127.0.0.1"))
            default:
                continue
            }
        }

        return listeners
    }

    private static func workingDirectories(in output: String) -> [Int: String] {
        var directories: [Int: String] = [:]
        var pid: Int?
        for line in output.split(whereSeparator: \.isNewline) {
            if line.first == "p" {
                pid = Int(line.dropFirst())
            } else if line.first == "n", let pid {
                directories[pid] = String(line.dropFirst())
            }
        }
        return directories
    }

    private struct ServeConfig: Decodable {
        let tcp: [String: Transport]?
        let web: [String: WebServer]?
        let allowFunnel: [String: Bool]?

        enum CodingKeys: String, CodingKey {
            case tcp = "TCP"
            case web = "Web"
            case allowFunnel = "AllowFunnel"
        }
    }

    private struct Transport: Decodable {
        let https: Bool?

        enum CodingKeys: String, CodingKey {
            case https = "HTTPS"
        }
    }

    private struct WebServer: Decodable {
        let handlers: [String: Handler]

        enum CodingKeys: String, CodingKey {
            case handlers = "Handlers"
        }
    }

    private struct Handler: Decodable {
        let proxy: String?

        enum CodingKeys: String, CodingKey {
            case proxy = "Proxy"
        }
    }
}
