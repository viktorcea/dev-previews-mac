import Darwin
import Foundation

@main
struct DevPreviewsRunner {
    static func main() {
        let arguments = CommandLine.arguments
        guard arguments.count == 2, let port = Int(arguments[1]), (1...65535).contains(port) else {
            exit(EX_USAGE)
        }
        let controller = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Dev Previews Mac/previewctl").path
        let strings: [String] = [controller, "run", String(port)]
        var argv = strings.map { $0.withCString { strdup($0) } }
        argv.append(nil)
        _ = execv(controller, &argv)
        perror("Dev Previews Host")
        exit(EX_OSERR)
    }
}
