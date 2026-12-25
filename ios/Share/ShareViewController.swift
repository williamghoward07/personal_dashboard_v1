import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Saves a link or some text for the app to file. It works offline and never touches the sign-in.
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let host = UIHostingController(rootView: ShareView(items: (extensionContext?.inputItems as? [NSExtensionItem]) ?? []) { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) })
        addChild(host); view.addSubview(host.view); host.didMove(toParent: self)
        host.view.frame = view.bounds; host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }
}

private struct ShareView: View {
    let items: [NSExtensionItem], close: () -> Void
    @State private var title = ""
    @State private var url: String?
    @State private var ready = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Title", text: $title, axis: .vertical).lineLimit(1...5)
                    if let url { Text(url).font(.footnote).foregroundStyle(Theme.secondary).lineLimit(2) }
                }
                Section("Save to") {
                    Button("Inbox", systemImage: "tray") { save(.inbox) }
                    Button("Todos", systemImage: "checkmark.circle") { save(.todo) }
                }
                if url != nil, let spaces = TodaySnapshot.load()?.workspaces, !spaces.isEmpty {
                    Section("Workspaces") { ForEach(spaces) { w in Button(w.title, systemImage: "folder") { save(.workspace(w.id)) } } }
                }
                if let problem { Text(problem).foregroundStyle(Theme.danger) }
            }
            .disabled(!ready || (title.isEmpty && url == nil)).scrollContentBackground(.hidden).background(Theme.background)
            .navigationTitle("Study Copilot").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel", action: close) } }
        }
        .tint(Theme.accent).task { await read() }
    }

    private func read() async {
        for item in items {
            if title.isEmpty { title = item.attributedTitle?.string ?? item.attributedContentText?.string ?? "" }
            for provider in item.attachments ?? [] {
                if url == nil, provider.hasItemConformingToTypeIdentifier(UTType.url.identifier), let found = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL, found.scheme?.hasPrefix("http") == true { url = found.absoluteString }
                else if title.isEmpty, provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier), let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String { title = text }
            }
        }
        if url == nil, title.hasPrefix("http"), let link = URL(string: title.trimmingCharacters(in: .whitespacesAndNewlines)) { url = link.absoluteString; title = link.host() ?? title }
        ready = true
    }
    private func save(_ destination: InboxNote.Destination) {
        do { try InboxNote(text: title.isEmpty ? url ?? "" : title, url: url, destination: destination).save(); close() }
        catch { problem = "Couldn't save: \(error.localizedDescription)" }
    }
}
