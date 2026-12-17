import Foundation

enum StatusError: LocalizedError {
    case invalidTarget
    case ssh(String)
    case query(String)
    case timedOut
    case invalidOutput

    var errorDescription: String? {
        switch self {
        case .invalidTarget:
            "Enter an SSH target in the form user@hostname."
        case .ssh(let detail):
            detail.isEmpty ? "SSH could not connect to the host." : detail
        case .query(let detail):
            detail.isEmpty ? "The host could not report its preview status." : detail
        case .timedOut:
            "The host did not respond in time."
        case .invalidOutput:
            "The host returned an unreadable status report."
        }
    }

    var hostUnavailable: Bool {
        switch self {
        case .ssh, .timedOut: true
        default: false
        }
    }
}

enum PreviewAction: String, CaseIterable, Sendable {
    case start, stop, restart

    var title: String { rawValue.capitalized }

    var progress: String {
        switch self {
        case .start: "Starting…"
        case .stop: "Stopping…"
        case .restart: "Restarting…"
        }
    }
}

enum StatusClient {
    static func isValidTarget(_ target: String) -> Bool {
        !target.contains(where: { $0.isWhitespace }) && !target.hasPrefix("-") && target.range(of: #"^[A-Za-z0-9_][A-Za-z0-9_.-]*@[A-Za-z0-9][A-Za-z0-9.-]*$"#,
                     options: .regularExpression) != nil
    }

    static func fetch(target: String, names: [String: String]) throws -> PreviewSnapshot {
        let output = try run(target: target, command: statusQuery)
        do {
            return try PreviewSnapshot(output: output, names: names)
        } catch {
            throw StatusError.invalidOutput
        }
    }

    static func control(_ action: PreviewAction, port: Int, target: String) throws {
        guard (1...65535).contains(port) else { throw StatusError.invalidOutput }
        let command = #"""
        controller="$HOME/Library/Application Support/Dev Previews Mac/previewctl"
        if [ ! -x "$controller" ]; then
            printf '%s\n' 'Preview controls are unavailable on this host.' >&2
            exit 1
        fi
        exec "$controller"
        """# + " \(action.rawValue) \(port)"
        _ = try run(target: target, command: command)
    }

    static func run(target: String, command: String, timeout seconds: Double = 22) throws -> String {
        guard target.isEmpty || isValidTarget(target) else { throw StatusError.invalidTarget }

        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: false,
                                                attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: temp) }
        let outputFile = temp.appendingPathComponent("stdout")
        let errorFile = temp.appendingPathComponent("stderr")
        try Data().write(to: outputFile)
        try Data().write(to: errorFile)
        let output = try FileHandle(forWritingTo: outputFile)
        let errors = try FileHandle(forWritingTo: errorFile)
        defer {
            try? output.close()
            try? errors.close()
        }

        let process = Process()
        if target.isEmpty {
            process.executableURL = URL(fileURLWithPath: "/bin/sh")
            process.arguments = ["-c", command]
        } else {
            process.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
            process.arguments = [
                "-nT", "-o", "BatchMode=yes", "-o", "StrictHostKeyChecking=yes",
                "-o", "ForwardAgent=no", "-o", "ClearAllForwardings=yes",
                "-o", "PermitLocalCommand=no", "-o", "ConnectTimeout=5",
                target, command,
            ]
        }
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = output
        process.standardError = errors
        try process.run()

        let timeout = DispatchWorkItem {
            if process.isRunning { process.terminate() }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds, execute: timeout)
        process.waitUntilExit()
        timeout.cancel()

        if process.terminationReason == .uncaughtSignal {
            throw StatusError.timedOut
        }
        if process.terminationStatus != 0 {
            let diagnostic = try String(contentsOf: errorFile, encoding: .utf8)
            let detail = String(diagnostic.trimmingCharacters(in: .whitespacesAndNewlines).prefix(240))
            if !target.isEmpty && process.terminationStatus == 255 { throw StatusError.ssh(detail) }
            throw StatusError.query(detail)
        }

        return try String(contentsOf: outputFile, encoding: .utf8)
    }

    // Status sections are separated by the ASCII record separator. lsof uses its field output
    // format to keep paths with spaces intact.
    private static let statusQuery = #"""
    set -e
    PATH=/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin
    if ! command -v tailscale >/dev/null; then
        printf '%s\n' 'Tailscale CLI is unavailable on the host.' >&2
        exit 1
    fi
    tailscale serve status --json
    printf '\n\036\n'
    listeners=$(/usr/sbin/lsof -nP -a -i4TCP -sTCP:LISTEN -Fpcn) || [ "$?" -eq 1 ]
    printf '%s\n\036\n' "$listeners"
    pids=$(printf '%s\n' "$listeners" | /usr/bin/awk '/^p[0-9]+$/ {
        printf "%s%s", (count++ ? "," : ""), substr($0, 2)
    }')
    if [ -n "$pids" ]; then
        /usr/sbin/lsof -nP -a -p "$pids" -d cwd -Fpn || [ "$?" -eq 1 ]
    fi
    printf '\n\036\n'
    controller="$HOME/Library/Application Support/Dev Previews Mac/previewctl"
    if [ -x "$controller" ]; then
        "$controller" status || printf '[]\n'
    else
        printf '[]\n'
    fi
    printf '\n\036\n'
    backup="$HOME/Library/Application Support/Dev Previews Mac/Backup/registry-backup.py"
    if [ -f "$HOME/Library/Application Support/Dev Previews Mac/Backup/recipient.txt" ]; then
        "$backup" status 2>/dev/null || printf '{"state":"unavailable"}\n'
    fi
    """#
}
