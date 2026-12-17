import Foundation
import NetFS

enum ProjectFolder: Sendable {
    case local(URL)
    case share(share: URL, path: [String])

    init?(directory: String?, sharedPath: [String]?, remoteHost: String?) {
        if let remoteHost {
            guard let parts = sharedPath, let name = parts.first,
                  parts.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." && !$0.contains("/") }) else { return nil }
            var share = URLComponents()
            share.scheme = "smb"
            share.host = remoteHost
            share.path = "/" + name
            guard let url = share.url else { return nil }
            self = .share(share: url, path: Array(parts.dropFirst()))
        } else {
            guard let directory, directory.hasPrefix("/") else { return nil }
            self = .local(URL(fileURLWithPath: directory, isDirectory: true))
        }
    }

    static func matches(_ source: URL, share: URL) -> Bool {
        let slash = CharacterSet(charactersIn: "/")
        let dot = CharacterSet(charactersIn: ".")
        return source.scheme?.lowercased() == "smb" &&
            source.host?.lowercased().trimmingCharacters(in: dot) ==
                share.host?.lowercased().trimmingCharacters(in: dot) &&
            source.path.trimmingCharacters(in: slash).lowercased() ==
                share.path.trimmingCharacters(in: slash).lowercased()
    }

    static func mountedShare(for share: URL) -> URL? {
        let key = URLResourceKey.volumeURLForRemountingKey
        let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: [key], options: []) ?? []
        return volumes.first { volume in
            guard let source = try? volume.resourceValues(forKeys: [key]).volumeURLForRemounting,
                  source.scheme?.lowercased() == "smb" else { return false }
            return matches(source, share: share)
        }
    }

    // NetFS provides the macOS authentication dialog and returns the actual mount path.
    static func mountShare(_ share: URL) throws -> URL? {
        var mountPoints: Unmanaged<CFArray>?
        let options = NSMutableDictionary(dictionary: ["UIOption": "AllowUI"])
        let status = NetFSMountURLSync(share as CFURL, nil, nil, nil, options as CFMutableDictionary, nil, &mountPoints)
        let paths = mountPoints?.takeRetainedValue() as? [String]
        if status == -128 { return nil }
        if status == 0 || status == EEXIST {
            if let path = paths?.first {
                return URL(fileURLWithPath: path, isDirectory: true)
            }
            if let mount = mountedShare(for: share) { return mount }
        }
        throw FolderError.connection(status)
    }

    static func existingDirectory(_ url: URL) throws -> URL {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw FolderError.unavailable
        }
        return url.resolvingSymlinksInPath()
    }

    private enum FolderError: LocalizedError {
        case connection(Int32)
        case unavailable

        var errorDescription: String? {
            switch self {
            case .connection(let status): "Could not connect to the shared folder (macOS error \(status))."
            case .unavailable: "The project folder is unavailable. Check that its storage is mounted."
            }
        }
    }
}
