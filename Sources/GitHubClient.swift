import Foundation

struct GitHubRepository: Decodable, Identifiable, Sendable {
    let nameWithOwner: String
    let defaultBranch: String
    let directory: String?
    let destination: String

    var id: String { nameWithOwner }
    var name: String { nameWithOwner.split(separator: "/").last.map(String.init) ?? nameWithOwner }
    var url: URL? { URL(string: "https://github.com/\(nameWithOwner)") }
}

enum GitHubClient {
    static func fetch(target: String) throws -> [GitHubRepository] {
        try run(["list"], target: target, timeout: 40)
    }

    static func clone(_ repository: GitHubRepository, branch: String, target: String) throws -> GitHubRepository {
        try run(["clone", "--", repository.nameWithOwner, branch], target: target, timeout: 330)
    }

    private static func run<Value: Decodable>(_ arguments: [String], target: String,
                                               timeout: Double) throws -> Value {
        guard let url = Bundle.main.url(forResource: "github-catalog", withExtension: "py") else {
            throw StatusError.query("The GitHub integration is missing from this build.")
        }
        let script = try String(contentsOf: url, encoding: .utf8)
        let hostArguments = target.isEmpty ? arguments : ["--login-session"] + arguments
        let quotedArguments = hostArguments.map { "'" + $0.replacingOccurrences(of: "'", with: "'\\''") + "'" }
            .joined(separator: " ")
        let command = """
        set -e
        export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin
        if ! command -v python3 >/dev/null; then
            printf '%s\\n' 'Install Python 3 on this Mac to use the GitHub integration.' >&2
            exit 1
        fi
        catalog_script=$(/usr/bin/mktemp -t dev-previews-github)
        trap '/bin/rm "$catalog_script"' EXIT
        /bin/cat >"$catalog_script" <<'DEV_PREVIEWS_GITHUB'
        \(script)
        DEV_PREVIEWS_GITHUB
        python3 "$catalog_script" \(quotedArguments)
        """
        let response = try StatusClient.run(target: target, command: command, timeout: timeout)
        return try JSONDecoder().decode(Value.self, from: Data(response.utf8))
    }
}
