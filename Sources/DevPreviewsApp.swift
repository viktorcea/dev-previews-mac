import AppKit
import Combine
import SwiftUI

@main
struct DevPreviewsApp {
    static let testLabel = CommandLine.arguments.contains("--test-label")
    static let menuName = testLabel ? "Dev Previews Test" : "Dev Previews"

    @MainActor
    static func main() {
        let arguments = CommandLine.arguments
        if arguments.contains("--demo") {
            _ = NSApplication.shared
            let sample = SampleMenu()
            withExtendedLifetime(sample) { sample.run(store: .sample()) }
            return
        }
        if let index = arguments.firstIndex(of: "--control") {
            do {
                guard arguments.indices.contains(index + 2),
                      let action = PreviewAction(rawValue: arguments[index + 1]),
                      let port = Int(arguments[index + 2]) else { throw StatusError.invalidOutput }
                try StatusClient.control(action, port: port, target: PreviewStore.savedTarget)
            } catch {
                FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
            return
        }
        if arguments.contains("--mobile-status") {
            do {
                let snapshot = try StatusClient.fetch(target: "", names: PreviewStore.previewNames(for: ""))
                let rows = snapshot.previews.compactMap(MobilePreview.init)
                FileHandle.standardOutput.write(try JSONEncoder().encode(rows))
            } catch {
                FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
            return
        }
        if arguments.contains("--github-check") {
            do {
                for repo in try GitHubClient.fetch(target: PreviewStore.savedTarget) {
                    print("\(repo.nameWithOwner)\t\(repo.defaultBranch)\t\(repo.directory ?? "Available to clone")")
                }
            } catch {
                FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
            return
        }
        if arguments.contains("--check") {
            do {
                let snapshot = try StatusClient.fetch(target: PreviewStore.savedTarget,
                                                      names: PreviewStore.previewNames(for: PreviewStore.savedTarget))
                if let backup = snapshot.backup {
                    print([backup.title, backup.summary].compactMap { $0 }.joined(separator: " · "))
                }
                for preview in snapshot.previews {
                    print("\(preview.port)\t\(preview.isListening ? "Running" : "Stopped")\t\(preview.name)")
                    for url in preview.urls { print("  \(url.absoluteString)") }
                    if let liveURL = preview.liveURL { print("  Live: \(liveURL.absoluteString)") }
                }
                if snapshot.previews.isEmpty { print("No preview servers found.") }
            } catch {
                FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
                exit(EXIT_FAILURE)
            }
            return
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate {
    private let store = PreviewStore()
    private lazy var menuPanel = MenuPanel(store: store)
    private var item: NSStatusItem?
    private var badgeSubscription: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: DevPreviewsApp.testLabel ? NSStatusItem.variableLength : NSStatusItem.squareLength)
        self.item = item
        if let button = item.button {
            if DevPreviewsApp.testLabel {
                button.title = "Test"
            } else {
                button.image = PreviewArtwork.glyph
            }
            let badge = PreviewStatusBadge(frame: button.bounds)
            badge.autoresizingMask = [.width, .height]
            badge.setAccessibilityElement(false)
            button.addSubview(badge)
            badgeSubscription = store.$hasRunningPreview.removeDuplicates().sink { [weak button, weak badge] running in
                badge?.isHidden = !running || DevPreviewsApp.testLabel
                let label = DevPreviewsApp.menuName + (running ? ", previews running" : "")
                button?.toolTip = label
                button?.setAccessibilityLabel(label)
            }
            button.target = self
            button.action = #selector(toggleMenu(_:))
        }
        store.refreshStatus()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if let button = item?.button, !menuPanel.isVisible {
            showMenu(from: button)
        }
        return false
    }

    @objc private func toggleMenu(_ sender: NSStatusBarButton) {
        if menuPanel.isVisible {
            menuPanel.hide()
        } else {
            showMenu(from: sender)
        }
    }

    private func showMenu(from button: NSStatusBarButton) {
        store.refresh()
        menuPanel.show(relativeTo: button)
    }
}

@MainActor
final class PreviewStore: ObservableObject {
    @Published private(set) var target = savedTarget
    @Published private(set) var backup: BackupStatus?
    @Published private(set) var previews: [DevPreview] = []
    @Published private(set) var checking = false
    @Published private(set) var error: StatusError?
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var copiedLink: URL?
    @Published private(set) var hasRunningPreview = false
    @Published private(set) var actions: [Int: PreviewAction] = [:]
    @Published private(set) var actionError: String?
    @Published private(set) var isShowingProjectFolder = false
    @Published private(set) var githubRepositories: [GitHubRepository] = []
    @Published private(set) var githubEnabled = UserDefaults.standard.bool(forKey: "githubEnabled")
    @Published private(set) var checkingGitHub = false
    @Published private(set) var githubError: String?
    @Published private(set) var cloningRepository: String?

    private var indexURL: URL?
    private var refreshQueued = false
    private var request = UUID()

    static var savedTarget: String {
        UserDefaults.standard.string(forKey: "sshTarget") ?? ""
    }

    static func previewNames(for target: String) -> [String: String] {
        let defaults = UserDefaults.standard
        if let namesTarget = defaults.string(forKey: "previewNamesTarget"), target != namesTarget {
            return [:]
        }
        return defaults.dictionary(forKey: "previewNames") as? [String: String] ?? [:]
    }

    var isLocal: Bool { target.isEmpty }

    var lastSSHTarget: String {
        isLocal ? UserDefaults.standard.string(forKey: "lastSSHTarget") ?? "" : target
    }

    var shortURL: URL? {
        indexURL ?? previews.lazy.flatMap(\.urls).first { $0.port == nil && $0.path == "/" }
    }

    var alternateURLs: [URL] {
        Array(Set(previews.flatMap { $0.urls.dropFirst().filter { $0 != shortURL } }))
            .sorted { $0.absoluteString < $1.absoluteString }
    }

    var host: String {
        shortURL?.host() ?? previews.lazy.flatMap(\.urls).first?.host()
            ?? target.split(separator: "@").last.map(String.init) ?? "This Mac"
    }

    func saveTarget(_ target: String) {
        let lastRemote = target.isEmpty ? self.target : target
        if !lastRemote.isEmpty {
            UserDefaults.standard.set(lastRemote, forKey: "lastSSHTarget")
        }
        UserDefaults.standard.set(target, forKey: "sshTarget")
        guard self.target != target else {
            refresh()
            return
        }
        self.target = target
        request = UUID()
        backup = nil
        previews = []
        indexURL = nil
        hasRunningPreview = false
        actions = [:]
        actionError = nil
        refreshQueued = false
        lastUpdated = nil
        error = nil
        checking = false
        githubRepositories = []
        githubError = nil
        checkingGitHub = false
        refresh()
    }

    func refresh() {
        copiedLink = nil
        refreshStatus()
        if githubEnabled { refreshGitHub() }
    }

    func toggleGitHub() {
        githubEnabled.toggle()
        UserDefaults.standard.set(githubEnabled, forKey: "githubEnabled")
        githubRepositories = []
        githubError = nil
        if githubEnabled { refreshGitHub() }
    }

    private func refreshGitHub() {
        guard !checkingGitHub, cloningRepository == nil else { return }
        checkingGitHub = true
        let target = target
        let request = self.request
        Task {
            let result = await Task.detached {
                Result { try GitHubClient.fetch(target: target) }
            }.value
            guard self.request == request else { return }
            checkingGitHub = false
            switch result {
            case .success(let repositories):
                githubRepositories = repositories
                githubError = nil
            case .failure(let error):
                githubError = error.localizedDescription
            }
        }
    }

    func clone(_ repository: GitHubRepository) {
        guard cloningRepository == nil, !checkingGitHub, githubError == nil,
              repository.directory == nil else { return }
        let target = target
        let request = self.request
        let field = NSTextField(string: repository.defaultBranch)
        field.frame = NSRect(x: 0, y: 0, width: 280, height: 24)
        field.placeholderString = "Branch name"
        field.setAccessibilityLabel("Branch name")
        let prompt = NSAlert()
        prompt.messageText = "Clone \(repository.name)?"
        let destination = isLocal ? "This Mac" : host
        prompt.informativeText = "\(destination)\n\(repository.destination)\n\nChoose the GitHub branch to clone."
        prompt.accessoryView = field
        prompt.addButton(withTitle: "Clone")
        prompt.addButton(withTitle: "Cancel")
        prompt.window.initialFirstResponder = field
        NSApp.activate()
        guard prompt.runModal() == .alertFirstButtonReturn,
              self.request == request else { return }
        let branch = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !branch.isEmpty else {
            actionError = "\(repository.name) · Enter a branch name."
            return
        }
        actionError = nil
        cloningRepository = repository.id
        Task {
            let result = await Task.detached {
                Result { try GitHubClient.clone(repository, branch: branch, target: target) }
            }.value
            cloningRepository = nil
            guard self.request == request else {
                refreshGitHub()
                return
            }
            switch result {
            case .success(let checkout):
                if let index = githubRepositories.firstIndex(where: { $0.id == checkout.id }) {
                    githubRepositories[index] = checkout
                }
            case .failure(let error):
                actionError = "\(repository.name) · \(error.localizedDescription)"
                refreshGitHub()
            }
        }
    }

    func refreshStatus() {
        guard !checking else { return }
        checking = true
        let target = target
        let names = Self.previewNames(for: target)
        let request = self.request

        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try StatusClient.fetch(target: target, names: names) }
            }.value
            guard self.request == request else { return }
            checking = false
            switch result {
            case .success(let snapshot):
                backup = snapshot.backup
                previews = snapshot.previews
                indexURL = snapshot.indexURL
                hasRunningPreview = snapshot.previews.contains { $0.isListening && !$0.urls.isEmpty }
                lastUpdated = .now
                error = nil
            case .failure(let error):
                if backup != nil { backup = BackupStatus(state: .unavailable, timestamp: nil, count: nil) }
                hasRunningPreview = false
                self.error = error as? StatusError ?? .query(error.localizedDescription)
            }
            if refreshQueued {
                refreshQueued = false
                refreshStatus()
            }
        }
    }

    func control(_ action: PreviewAction, preview: DevPreview) {
        let port = preview.port
        guard error == nil, actions[port] == nil,
              preview.managed?.allows(action) == true else { return }
        actions[port] = action
        actionError = nil
        let target = target
        let request = self.request
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try StatusClient.control(action, port: port, target: target) }
            }.value
            guard self.request == request else { return }
            actions[port] = nil
            if case .failure(let error) = result {
                actionError = "\(preview.name) · \(error.localizedDescription)"
            }
            if checking {
                refreshQueued = true
            } else {
                refreshStatus()
            }
        }
    }

    func projectFolder(for preview: DevPreview) -> ProjectFolder? {
        ProjectFolder(directory: preview.managed?.directory, sharedPath: preview.managed?.sharedPath,
                      remoteHost: isLocal ? nil : host)
    }

    func projectFolder(for repo: GitHubRepository) -> ProjectFolder? {
        ProjectFolder(directory: repo.directory, sharedPath: nil, remoteHost: isLocal ? nil : host)
    }

    func showInFinder(_ folder: ProjectFolder, project: String) {
        guard !isShowingProjectFolder else { return }
        isShowingProjectFolder = true
        actionError = nil
        let request = self.request

        Task {
            defer { isShowingProjectFolder = false }
            do {
                let directory: URL
                switch folder {
                case .local(let url):
                    directory = url
                case .share(let share, let path):
                    let mount: URL
                    if let existing = await Task.detached(operation: { ProjectFolder.mountedShare(for: share) }).value {
                        mount = existing
                    } else {
                        guard self.request == request, confirmShareConnection(share: share, project: project) else { return }
                        guard let connected = try await Task.detached(operation: { try ProjectFolder.mountShare(share) }).value else {
                            return
                        }
                        mount = connected
                    }
                    directory = path.reduce(mount) { $0.appendingPathComponent($1, isDirectory: true) }
                }
                let verified = try await Task.detached(operation: { try ProjectFolder.existingDirectory(directory) }).value
                guard self.request == request else { return }
                NSWorkspace.shared.activateFileViewerSelecting([verified])
            } catch {
                guard self.request == request else { return }
                actionError = "\(project) · \(error.localizedDescription)"
            }
        }
    }

    private func confirmShareConnection(share: URL, project: String) -> Bool {
        let prompt = NSAlert()
        prompt.messageText = "Connect to the shared folder?"
        prompt.informativeText = "Connect to \(share.absoluteString) to show \(project) in Finder."
        prompt.addButton(withTitle: "Connect")
        prompt.addButton(withTitle: "Cancel")
        NSApp.activate()
        return prompt.runModal() == .alertFirstButtonReturn
    }

    func copy(_ url: URL) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        if pasteboard.setString(url.absoluteString, forType: .string) {
            copiedLink = url
        }
    }
}

extension PreviewStore {
    static func sample() -> PreviewStore {
        let store = PreviewStore()
        store.target = ""
        store.indexURL = URL(string: "https://studio.example.ts.net/")
        store.hasRunningPreview = true
        store.githubEnabled = true
        store.lastUpdated = Date()
        store.backup = BackupStatus(state: .verified, timestamp: Date().timeIntervalSince1970, count: 4)
        let projects: [(String, String?)] = [
            ("Portfolio", "vercel"), ("Editorial dashboard", "netlify"),
            ("Design journal", "other"), ("Component library", nil)
        ]
        for (offset, project) in projects.enumerated() {
            let (name, provider) = project
            let port = 4301 + offset
            let running = provider != nil
            let row = ManagedPreview(port: port, name: name,
                liveURL: provider.map { "https://example.org/\($0)" }, hostingProvider: provider,
                directory: nil, sharedPath: nil, mobile: false, enabled: running, loaded: running,
                holdingPort: running, ownsPort: running, waitingForStorage: false)
            store.previews.append(DevPreview(port: port, name: name, isListening: running,
                urls: [URL(string: "https://studio.example.ts.net:\(port)/")!], managed: row))
        }
        store.githubRepositories = ["editorial-dashboard", "layout-playground"].map { name in
            GitHubRepository(nameWithOwner: "example/" + name, defaultBranch: "main",
                directory: name.hasPrefix("editorial") ? "/example" : nil, destination: "/example")
        }
        return store
    }
}
