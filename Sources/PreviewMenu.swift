import AppKit
import SwiftUI

// Keep the property wrapper available with Command Line Tools that lack SwiftUI's macro plugin.
private typealias MenuState<Value> = SwiftUI.State<Value>

struct PreviewMenu: View {
    static let width: CGFloat = 380

    @ObservedObject var store: PreviewStore
    let heightChanged: (CGFloat) -> Void
    @MenuState private var editing = false
    @MenuState private var targetDraft = ""
    @FocusState private var targetFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if editing {
                setup
            } else {
                Divider()
                results
                if store.githubEnabled {
                    Divider()
                    githubSection
                }
                if let actionError = store.actionError {
                    Label(actionError, systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(3)
                }
                footer
            }
        }
        .padding(14)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            RoundedRectangle(cornerRadius: 13)
                .fill(Color(red: 0.105, green: 0.128, blue: 0.155))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 13)
                .strokeBorder(.white.opacity(0.15))
                .allowsHitTesting(false)
        }
        .environment(\.colorScheme, .dark)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }, action: heightChanged)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 9) {
            Image(nsImage: PreviewArtwork.glyph)
                .renderingMode(.template)
                .frame(width: 29, height: 29)
                .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
                .overlay(alignment: .topLeading) {
                    if store.hasRunningPreview {
                        Circle()
                            .fill(Color(nsColor: .systemGreen))
                            .frame(width: 3.5, height: 3.5)
                            .offset(x: 7, y: 6)
                    }
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(DevPreviewsApp.menuName).font(.headline)
                hostLabel
            }
            Spacer(minLength: 8)
            if store.checking {
                ProgressView().controlSize(.small)
                    .accessibilityLabel("Checking host")
            } else {
                Button(action: store.refresh) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh")
                .accessibilityLabel("Refresh")
            }
            Menu {
                if let backup = store.backup {
                    Section("Registry backup") {
                        Text(backup.detail)
                        if let summary = backup.summary { Text("Last snapshot · \(summary)") }
                    }
                    Divider()
                }
                Button(store.isLocal ? "Connect to SSH Host…" : "Edit SSH Host…") {
                    targetDraft = store.lastSSHTarget
                    editing = true
                    targetFocused = true
                }
                if !store.isLocal {
                    Button("Use This Mac") {
                        editing = false
                        store.saveTarget("")
                    }
                }
                Button(store.githubEnabled ? "Hide GitHub projects" : "Show GitHub projects") {
                    store.toggleGitHub()
                }
                .disabled(store.checkingGitHub || store.cloningRepository != nil)
                if !store.alternateURLs.isEmpty {
                    Divider()
                    ForEach(store.alternateURLs, id: \.self) { url in
                        Button("Copy \(url.absoluteString)") { store.copy(url) }
                    }
                }
                Divider()
                Button("Quit " + DevPreviewsApp.menuName) { NSApplication.shared.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("Options")
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private var hostLabel: some View {
        Group {
            if let shortURL = store.shortURL {
                Button {
                    store.copy(shortURL)
                } label: {
                    HStack(spacing: 4) {
                        Text(store.host)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: store.copiedLink == shortURL ? "checkmark" : "doc.on.doc")
                            .font(.caption2)
                    }
                }
                .buttonStyle(.borderless)
                .help("Copy \(shortURL.absoluteString)")
                .accessibilityLabel("Copy base URL")
            } else {
                Text(store.host)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SSH host").font(.subheadline.weight(.semibold))
            TextField("user@hostname", text: $targetDraft)
                .textFieldStyle(.roundedBorder)
                .focused($targetFocused)
                .onSubmit(save)
                .accessibilityLabel("SSH host")
            Text("Use the same target you already connect to in Terminal.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { editing = false }
                Button("Save", action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!StatusClient.isValidTarget(trimmedTarget))
            }
        }
        .onAppear { targetFocused = true }
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let error = store.error {
                VStack(alignment: .leading, spacing: 4) {
                    Label(error.hostUnavailable ? "Host unavailable" : "Status unavailable",
                          systemImage: "exclamationmark.triangle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.orange)
                    Text(error.localizedDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
                .padding(.vertical, 3)
            }

            if store.previews.isEmpty {
                if store.error == nil {
                    Text(store.checking ? "Checking the host…" : "No preview servers found.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                }
            } else if store.previews.count > 4 {
                ScrollView { rows }.frame(height: 290)
            } else {
                rows
            }
        }
    }

    private var rows: some View {
        VStack(spacing: 5) {
            ForEach(store.previews) { preview in
                previewRow(preview)
            }
        }
    }

    private var githubSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("GitHub").font(.subheadline.weight(.semibold))
                Spacer()
                if store.checkingGitHub {
                    ProgressView().controlSize(.small)
                        .accessibilityLabel("Checking GitHub")
                }
            }
            if let error = store.githubError {
                Text(error).font(.caption).foregroundStyle(.secondary).lineLimit(3)
            }
            if store.githubRepositories.count > 3 {
                ScrollView { githubRows }.frame(height: 145)
            } else if !store.githubRepositories.isEmpty {
                githubRows
            } else if store.githubError == nil {
                Text(store.checkingGitHub ? "Loading repositories…" : "No repositories tagged dev-previews.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var githubRows: some View {
        VStack(spacing: 5) {
            ForEach(store.githubRepositories) { repo in
                githubRow(repo)
            }
        }
    }

    private func githubRow(_ repo: GitHubRepository) -> some View {
        let folder = store.projectFolder(for: repo)
        return HStack(spacing: 9) {
            VStack(alignment: .leading, spacing: 4) {
                Text(repo.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(githubStatus(for: repo))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Menu {
                if repo.directory == nil {
                    Button("Clone from GitHub…") { store.clone(repo) }
                        .disabled(store.cloningRepository != nil || store.checkingGitHub || store.githubError != nil)
                }
                if let folder {
                    Button("Show in Finder") { store.showInFinder(folder, project: repo.name) }
                        .disabled(store.isShowingProjectFolder)
                }
                if let url = repo.url {
                    Button("Open on GitHub") { NSWorkspace.shared.open(url) }
                }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .frame(width: 24, height: 24)
            .help("Manage \(repo.name) GitHub checkout")
            .accessibilityLabel("GitHub actions for \(repo.name)")
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
    }

    private func githubStatus(for repo: GitHubRepository) -> String {
        if store.cloningRepository == repo.id { return "Cloning…" }
        if store.githubError != nil { return "Last known" }
        return repo.directory == nil ? "Available to clone" : "Cloned"
    }

    private func previewRow(_ preview: DevPreview) -> some View {
        let folder = store.projectFolder(for: preview)
        return HStack(spacing: 9) {
            Circle()
                .fill(statusColor(for: preview))
                .frame(width: 7, height: 7)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(preview.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 5) {
                    Text(String(preview.port)).monospacedDigit()
                    Text("·").accessibilityHidden(true)
                    Text(status(for: preview))
                    if preview.managed?.enabled == true {
                        Text("· At login")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            linkActions(for: preview)
            if let job = preview.managed {
                Menu {
                    ForEach(PreviewAction.allCases, id: \.self) { action in
                        Button(action.title) { store.control(action, preview: preview) }
                            .disabled(!job.allows(action) || store.error != nil || store.actions[preview.port] != nil)
                    }
                    if let folder {
                        Divider()
                        Button("Show in Finder") { store.showInFinder(folder, project: preview.name) }
                            .disabled(store.isShowingProjectFolder)
                    }
                    if let liveURL = preview.liveURL {
                        Divider()
                        if let privateURL = preview.openURL(isLocal: store.isLocal) {
                            Button("Copy private URL") { store.copy(privateURL) }
                        }
                        Button("Copy live URL") { store.copy(liveURL) }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .frame(width: 24, height: 24)
                .disabled(folder == nil && preview.liveURL == nil &&
                          (store.error != nil || store.actions[preview.port] != nil))
                .help("Manage \(preview.name)")
                .accessibilityLabel("Manage \(preview.name)")
            } else {
                Color.clear.frame(width: 24, height: 24).accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 8)
        .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 7))
    }

    private func linkActions(for preview: DevPreview) -> some View {
        let link = preview.openURL(isLocal: store.isLocal)
        return HStack(spacing: 4) {
            Group {
                if let privateURL = link {
                    openLink(privateURL, icon: .server, title: preview.urls.isEmpty ? "Open on this Mac" : "Open private preview", name: preview.name)
                        .disabled(!preview.isListening || preview.managed?.conflictingListener == true || store.error != nil)
                } else {
                    Color.clear.accessibilityHidden(true)
                }
            }
            .frame(width: 24, height: 24)

            Group {
                if let liveURL = preview.liveURL {
                    openLink(liveURL, icon: .live(preview.provider(for: liveURL)), title: "Open live site", name: preview.name)
                } else if let privateURL = link {
                    Button { store.copy(privateURL) } label: {
                        Group {
                            if store.copiedLink == privateURL {
                                Image(systemName: "checkmark").font(.system(size: 13))
                            } else {
                                PreviewLinkIcon.copy
                            }
                        }
                        .frame(width: 24, height: 24)
                    }
                    .buttonStyle(.borderless)
                    .help("Copy \(privateURL.absoluteString)")
                    .accessibilityLabel("Copy \(preview.name) URL")
                } else {
                    Color.clear.accessibilityHidden(true)
                }
            }
            .frame(width: 24, height: 24)
        }
        .frame(width: 52, height: 24)
    }

    private func openLink(_ url: URL, icon: PreviewLinkIcon, title: String, name: String) -> some View {
        Button {
            NSWorkspace.shared.open(url)
        } label: {
            icon.frame(width: 24, height: 24)
        }
        .buttonStyle(.borderless)
        .help(title)
        .accessibilityLabel("\(title) for \(name)")
    }

    private var footer: some View {
        Group {
            if let link = store.copiedLink {
                Label("Copied \(link.absoluteString)", systemImage: "checkmark")
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else if let updated = store.lastUpdated {
                HStack(spacing: 6) {
                    if let backup = store.backup {
                        let verified = backup.state == .verified
                        let pending = [.pending, .waiting, .changed].contains(backup.state)
                        Label(backup.title, systemImage: verified ? "checkmark.shield.fill" :
                              (pending ? "clock" : "exclamationmark.triangle.fill"))
                            .foregroundStyle(verified ? Color.green : .orange)
                            .help([backup.detail, backup.summary].compactMap { $0 }.joined(separator: "\n"))
                            .accessibilityValue(backup.summary ?? backup.detail)
                        Spacer(minLength: 0)
                    }
                    Text("Updated \(updated, format: .dateTime.hour().minute().second())")
                }
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }

    private func statusColor(for preview: DevPreview) -> Color {
        if store.error != nil { return .gray }
        if store.actions[preview.port] != nil || preview.managed?.conflictingListener == true {
            return .orange
        }
        return preview.isListening ? .green : .orange
    }

    private func status(for preview: DevPreview) -> String {
        if store.error != nil { return "Last known" }
        if let action = store.actions[preview.port] { return action.progress }
        if let job = preview.managed {
            if job.conflictingListener { return "External process" }
            if job.enabled && job.waitingForStorage { return "Waiting for storage" }
            if job.loaded && !job.ownsPort { return "Starting…" }
        }
        if !preview.isListening { return "Stopped" }
        return preview.urls.isEmpty ? "Local only" : "Running"
    }

    private var trimmedTarget: String {
        targetDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func save() {
        guard StatusClient.isValidTarget(trimmedTarget) else { return }
        store.saveTarget(trimmedTarget)
        editing = false
    }
}
