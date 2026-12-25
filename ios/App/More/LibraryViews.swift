import SwiftUI
import StudyKit

/// Prompts to copy, and saved Perplexity threads.
struct ResearchView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var prompt: Prompt?
    @State private var link: PerplexityLink?
    var body: some View {
        let store = model.store, hit = { (parts: [String]) in query.isEmpty || parts.contains { $0.localizedCaseInsensitiveContains(query) } }
        let prompts = store.rows(Prompt.self).filter { hit([$0.title, $0.prompt]) }.sorted { $0.title < $1.title }
        let folders = Dictionary(grouping: store.rows(PerplexityLink.self).filter { hit([$0.title, $0.folder]) }, by: \.folder).sorted { $0.key < $1.key }
        List {
            Section {
                if prompts.isEmpty { Text(query.isEmpty ? "Save a prompt you use often, then copy it with one tap." : "No prompt matches that.").foregroundStyle(Theme.secondary) }
                ForEach(prompts) { p in
                    Button { UIPasteboard.general.string = p.prompt; model.say("Copied “\(p.title)”") } label: { HStack { VStack(alignment: .leading, spacing: 3) { Text(p.title); Text(p.prompt).font(.subheadline).foregroundStyle(Theme.secondary).lineLimit(2) }; Spacer(); Image(systemName: "doc.on.doc").foregroundStyle(Theme.secondary) } }
                        .accessibilityHint("Copies the prompt")
                        .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { store.delete(Prompt.self, p.id, summary: "Delete “\(p.title)”"); model.say("Deleted “\(p.title)”") { store.insert(p, summary: "Restore “\(p.title)”") } }.tint(Theme.danger); Button("Edit", systemImage: "pencil") { prompt = p }.tint(Theme.accent) }
                        .contextMenu { Button("Edit", systemImage: "pencil") { prompt = p } }
                }
            } header: { Text("Prompts") }
            ForEach(folders, id: \.key) { name, links in
                Section("Perplexity: \(name)") {
                    ForEach(links.sorted { $0.createdAt > $1.createdAt }) { l in
                        OutsideLink(l.title, l.url)
                            .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { store.delete(PerplexityLink.self, l.id, summary: "Delete “\(l.title)”"); model.say("Deleted “\(l.title)”") { store.insert(l, summary: "Restore “\(l.title)”") } }.tint(Theme.danger); Button("Edit", systemImage: "pencil") { link = l }.tint(Theme.accent) }
                    }
                }
            }
        }
        .studyList().syncsOnPull(model).searchable(text: $query).navigationTitle("Research").navigationBarTitleDisplayMode(.inline)
        .toolbar { Menu("Add", systemImage: "plus") { Button("New prompt", systemImage: "text.badge.plus") { prompt = Prompt(prompt: "", title: "") }; Button("Save a Perplexity thread", systemImage: "link.badge.plus") { link = PerplexityLink(folder: folders.first?.key ?? "General", title: "", url: "") } } }
        .sheet(item: $prompt) { p in
            SimpleForm("Prompt", ready: { !$0.title.isEmpty && !$0.prompt.isEmpty }, value: p) { v in TextField("Title", text: v.title); TextField("Prompt", text: v.prompt, axis: .vertical).lineLimit(5...20) } save: { v in
                if store.row(Prompt.self, v.id) == nil { store.insert(v, summary: "Add “\(v.title)”") } else { store.update(Prompt.self, v.id, [.title: .string(v.title), .prompt: .string(v.prompt)], summary: "Edit “\(v.title)”") }
            }
        }
        .sheet(item: $link) { l in
            SimpleForm("Perplexity thread", ready: { LinkLogic.normalize($0.url) != nil && !$0.title.isEmpty }, value: l) { v in TextField("Link", text: v.url).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled(); TextField("Title", text: v.title); TextField("Folder", text: v.folder) } save: { v in
                let url = LinkLogic.normalize(v.url) ?? v.url, folder = v.folder.isEmpty ? "General" : v.folder
                if store.row(PerplexityLink.self, v.id) == nil { store.insert(PerplexityLink(id: v.id, folder: folder, title: v.title, url: url), summary: "Save “\(v.title)”") } else { store.update(PerplexityLink.self, v.id, [.title: .string(v.title), .url: .string(url), .folder: .string(folder)], summary: "Edit “\(v.title)”") }
            }
        }
    }
}

/// A small form in a sheet: edits a copy, and saves only on Save.
struct SimpleForm<Value, Fields: View>: View {
    @Environment(\.dismiss) private var dismiss
    let title: String, ready: (Value) -> Bool, save: (Value) -> Void, fields: (Binding<Value>) -> Fields
    @State private var value: Value
    init(_ title: String, ready: @escaping (Value) -> Bool, value: Value, @ViewBuilder fields: @escaping (Binding<Value>) -> Fields, save: @escaping (Value) -> Void) { self.title = title; self.ready = ready; self.fields = fields; self.save = save; _value = State(initialValue: value) }
    var body: some View {
        NavigationStack {
            Form { fields($value) }.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }; ToolbarItem(placement: .confirmationAction) { Button("Save") { save(value); dismiss() }.disabled(!ready(value)) } }
        }
    }
}

/// The home launcher's links first, then the whole library by folder.
struct AppsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @Environment(\.dynamicTypeSize) private var size
    @State private var query = ""
    @State private var editing: QuickLink?
    @State private var naming: LinkFolder?
    var body: some View {
        let store = model.store, links = store.rows(QuickLink.self).sorted { ($0.sortOrder, $0.id) < ($1.sortOrder, $1.id) }, folders = store.rows(LinkFolder.self).filter { $0.archivedAt == nil }.sorted { ($0.sortOrder, $0.id) < ($1.sortOrder, $1.id) }
        let live = links.filter { $0.archivedAt == nil && (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query) || $0.url.localizedCaseInsensitiveContains(query)) }, pinned = AppsLogic.resolveLauncherIds(launcherIds, available: live.map(\.id)).compactMap { id in live.first { $0.id == id } }
        List {
            if !pinned.isEmpty, query.isEmpty {
                Section("On your home page") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: size.isAccessibilitySize ? 140 : 84), spacing: 8)], spacing: 12) {
                        ForEach(pinned) { l in Button { open(l) } label: { VStack(spacing: 6) { Tile(link: l, color: color(l, folders)); Text(l.title).font(.caption).lineLimit(2).multilineTextAlignment(.center) }.frame(maxWidth: .infinity) }.buttonStyle(.plain).accessibilityHint("Opens outside the app") }
                    }.padding(.vertical, 6)
                }
            }
            ForEach(folders) { f in let held = live.filter { $0.folderId == f.id }; if !held.isEmpty || query.isEmpty { Section { ForEach(held) { row($0, folders) }; if held.isEmpty { Text("Empty").foregroundStyle(Theme.secondary) } } header: { HStack { Text(f.name); Spacer(); Button("Edit") { naming = f }.font(.subheadline) }.textCase(nil) } } }
            let loose = live.filter { l in !folders.contains { $0.id == l.folderId } }
            if !loose.isEmpty { Section(folders.isEmpty ? "" : "No folder") { ForEach(loose) { row($0, folders) } } }
            if live.isEmpty { query.isEmpty ? EmptyNote("No links yet", "square.grid.2x2", "Save the sites you open most.") : EmptyNote("No match", "magnifyingglass", "No link matches that.") }
            let old = links.filter { $0.archivedAt != nil }
            if !old.isEmpty, query.isEmpty { Section { DisclosureGroup("Archived (\(old.count))") { ForEach(old) { l in HStack { Text(l.title); Spacer(); Button("Restore") { store.setQuickLinkArchived(l, false) }.buttonStyle(.borderless) } } } } }
        }
        .studyList().syncsOnPull(model).searchable(text: $query).navigationTitle("Apps").navigationBarTitleDisplayMode(.inline)
        .toolbar { Menu("Add", systemImage: "plus") { Button("New link", systemImage: "link.badge.plus") { editing = QuickLink(sortOrder: 0, title: "", url: "") }; Button("New folder", systemImage: "folder.badge.plus") { naming = LinkFolder(color: "blue", name: "", sortOrder: (folders.map(\.sortOrder).max() ?? -1) + 1) } } }
        .sheet(item: $editing) { l in
            SimpleForm("Link", ready: { LinkLogic.normalize($0.url) != nil }, value: l) { v in
                TextField("Link", text: v.url).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled(); TextField("Name", text: v.title)
                Picker("Folder", selection: v.folderId) { Text("None").tag(String?.none); ForEach(folders) { Text($0.name).tag(String?.some($0.id)) } }
            } save: { v in
                if store.row(QuickLink.self, v.id) == nil { store.addQuickLink(v.url, title: v.title, folderId: v.folderId) } else { store.update(QuickLink.self, v.id, [.title: .string(v.title.isEmpty ? LinkLogic.domainOf(v.url) : v.title), .url: .string(LinkLogic.normalize(v.url) ?? v.url), .folderId: JSONValue(v.folderId)], summary: "Edit “\(v.title)”") }
            }
        }
        .sheet(item: $naming) { f in
            SimpleForm("Folder", ready: { !$0.name.isEmpty }, value: f) { v in TextField("Name", text: v.name); Picker("Colour", selection: v.color) { ForEach(["blue", "mint", "orange", "pink", "purple", "amber", "crimson", "neutral"], id: \.self) { Text($0.capitalized).tag($0) } } } save: { v in
                if store.row(LinkFolder.self, v.id) == nil { store.insert(v, summary: "Add folder “\(v.name)”") } else { store.update(LinkFolder.self, v.id, [.name: .string(v.name), .color: .string(v.color)], summary: "Edit folder “\(v.name)”") }
            }
        }
    }
    private var launcherIds: [String] { let ids = model.store.settings?.launcherLinkIds ?? []; return ids.isEmpty ? AppsLogic.seedLauncherIds(model.store.rows(QuickLink.self)) : ids }
    private func color(_ l: QuickLink, _ folders: [LinkFolder]) -> Color { Theme.named(folders.first { $0.id == l.folderId }?.color ?? "neutral") }
    private func open(_ l: QuickLink) { if let url = URL(string: l.url) { model.store.noteLinkOpened(l); openURL(url) } }
    private func row(_ l: QuickLink, _ folders: [LinkFolder]) -> some View {
        let on = launcherIds.contains(l.id)
        return Button { open(l) } label: { Label { RowText(l.title, LinkLogic.domainOf(l.url)) } icon: { Tile(link: l, color: color(l, folders), side: 30) } }.accessibilityHint("Opens outside the app")
            .swipeActions { Button("Archive", systemImage: "archivebox") { model.store.setQuickLinkArchived(l, true); model.say("Archived “\(l.title)”") { model.store.setQuickLinkArchived(l, false) } }.tint(Theme.warning); Button("Edit", systemImage: "pencil") { editing = l }.tint(Theme.accent) }
            .contextMenu { Button("Edit", systemImage: "pencil") { editing = l }; Button(on ? "Take off the home page" : "Put on the home page", systemImage: on ? "pin.slash" : "pin") { model.store.updateSettings([.launcherLinkIds: JSONValue(AppsLogic.toggleLauncherLink(launcherIds, l.id))]) } }
    }
}
private struct Tile: View {
    let link: QuickLink, color: Color
    var side: CGFloat = 48
    var body: some View { Text(link.title.prefix(1).uppercased()).font(.system(size: side * 0.45, weight: .semibold, design: .rounded)).foregroundStyle(color).frame(width: side, height: side).background(color.opacity(0.15), in: .rect(cornerRadius: side * 0.25)).accessibilityHidden(true) }
}
