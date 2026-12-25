import SwiftUI
import StudyKit
import UniformTypeIdentifiers

struct PlacesView: View {
    @Environment(AppModel.self) private var model
    @State private var editing: Place?
    @State private var query = ""
    var body: some View {
        let store = model.store, places = store.rows(Place.self).filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) || $0.address?.localizedCaseInsensitiveContains(query) == true }.sorted { $0.name < $1.name }
        List {
            if places.isEmpty { query.isEmpty ? EmptyNote("No places yet", "mappin.and.ellipse", "Add a cafe or building to say where you met someone.") : EmptyNote("No match", "magnifyingglass", "No place matches that.") }
            ForEach(places) { p in
                let met = PeopleLogic.peopleMet(at: p.id, interactions: store.rows(Interaction.self), links: store.rows(InteractionPerson.self), people: store.rows(Person.self))
                VStack(alignment: .leading, spacing: 4) {
                    Button { editing = p } label: { RowText(p.name, [PeopleLogic.placeCategoryLabel(p.category), p.address].compactMap { $0 }.joined(separator: " · ")) }.accessibilityHint("Edits this place")
                    if let notes = p.notes { Text(notes).font(.subheadline) }
                    if !met.isEmpty { Text("Met \(met.map(\.fullName).joined(separator: ", "))").font(.subheadline).foregroundStyle(Theme.secondary) }
                    if let map = PeopleLogic.mapURL(p) { OutsideLink("Map", map).font(.subheadline).buttonStyle(.borderless).frame(minHeight: 36) }
                }
                .swipeActions { Button("Delete", systemImage: "trash", role: .destructive) { store.delete(Place.self, p.id, summary: "Delete “\(p.name)”"); model.say("Deleted “\(p.name)”") { store.insert(p, summary: "Restore “\(p.name)”") } }.tint(Theme.danger) }
            }
        }
        .studyList().syncsOnPull(model).searchable(text: $query).navigationTitle("Places").navigationBarTitleDisplayMode(.inline)
        .toolbar { Button("Add a place", systemImage: "plus") { editing = Place(category: "cafe", name: "") } }
        .sheet(item: $editing) { PlaceEditor(place: $0) }
    }
}

private struct PlaceEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var place: Place
    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $place.name)
                Picker("Kind", selection: $place.category) { ForEach(PeopleLogic.placeCategories, id: \.value) { Text($0.label).tag($0.value) } }
                TextField("Address", text: Binding { place.address ?? "" } set: { place.address = $0.isEmpty ? nil : $0 }, axis: .vertical).textContentType(.fullStreetAddress)
                TextField("Notes", text: Binding { place.notes ?? "" } set: { place.notes = $0.isEmpty ? nil : $0 }, axis: .vertical)
            }
            .navigationTitle("Place").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if model.store.row(Place.self, place.id) == nil { model.store.insert(place, summary: "Add “\(place.name)”") } else { model.store.update(Place.self, place.id, [.name: .string(place.name), .category: .string(place.category), .address: JSONValue(place.address), .notes: JSONValue(place.notes)], summary: "Edit “\(place.name)”") }
                        dismiss()
                    }.disabled(place.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

/// Who Will follows, from Instagram's own export. Nothing here talks to Instagram.
struct FollowsView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var status = InstagramLogic.Status.all
    @State private var sort = InstagramLogic.Sort.followedDesc
    @State private var category: String?
    @State private var limit = 50
    @State private var importing = false
    @State private var busy = false
    @State private var editing: InstagramFollow?
    var body: some View {
        let store = model.store, all = store.rows(InstagramFollow.self), counts = InstagramLogic.counts(all)
        let shown = InstagramLogic.sort(InstagramLogic.filter(all, query: query, status: status, category: category), by: sort)
        List {
            Section {
                Picker("Show", selection: $status) { Text("All (\(counts.all))").tag(InstagramLogic.Status.all); Text("Linked (\(counts.linked))").tag(InstagramLogic.Status.linked); Text("Not linked (\(counts.unlinked))").tag(InstagramLogic.Status.unlinked) }
                let categories = InstagramLogic.categories(all)
                if !categories.isEmpty { Picker("Category", selection: $category) { Text("Any").tag(String?.none); Text("None").tag(String?.some("")); ForEach(categories, id: \.self) { Text($0).tag(String?.some($0)) } } }
            } footer: { if busy { HStack { ProgressView(); Text("Importing…") } } }
            Section {
                if shown.isEmpty { all.isEmpty ? EmptyNote("No follows yet", "camera", "Ask Instagram for a copy of your data as JSON, then import following.json from the menu. Importing again only adds new ones.") : EmptyNote("No match", "magnifyingglass", "No one matches these filters.") }
                ForEach(shown.prefix(limit)) { f in
                    Button { editing = f } label: { RowText(f.displayName ?? "@\(f.handle)", [f.displayName == nil ? nil : "@\(f.handle)", store.row(Person.self, f.personId).map { "Linked to \($0.fullName)" }, f.category].compactMap { $0 }.joined(separator: " · ")) }
                }
                if shown.count > limit { Button("Show more (\(shown.count - limit))") { limit += 100 } }
            }
        }
        .studyList().syncsOnPull(model).searchable(text: $query).navigationTitle("Follows").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu("More", systemImage: "ellipsis.circle") {
                Picker("Order", selection: $sort) { Text("Newest first").tag(InstagramLogic.Sort.followedDesc); Text("Oldest first").tag(InstagramLogic.Sort.followedAsc); Text("Handle").tag(InstagramLogic.Sort.handleAsc); Text("Name").tag(InstagramLogic.Sort.displayNameAsc) }
                Button("Import following.json", systemImage: "square.and.arrow.down") { importing = true }.disabled(busy)
                if !all.isEmpty { ShareLink(item: csv(shown), preview: SharePreview(InstagramLogic.exportFilename(now: Date()))) { Label("Export as CSV", systemImage: "square.and.arrow.up") } }
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in if case .success(let url) = result { load(url) } }
        .sheet(item: $editing) { FollowEditor(follow: $0) }
    }
    private func csv(_ follows: [InstagramFollow]) -> String { InstagramLogic.buildCsv(follows.map { .init(handle: $0.handle, displayName: $0.displayName, followedAt: $0.followedAt, category: $0.category, note: $0.note, personFullName: model.store.row(Person.self, $0.personId)?.fullName) }) }
    private func load(_ url: URL) {
        let open = url.startAccessingSecurityScopedResource(); defer { if open { url.stopAccessingSecurityScopedResource() } }
        guard let json = try? String(contentsOf: url, encoding: .utf8) else { return model.say("Couldn't read that file") }
        busy = true
        Task { defer { busy = false }; do { let n = try await model.store.importInstagram(json); model.say(n == 0 ? "Nothing new in that file" : "Added \(n) new") } catch { model.say("Couldn't import: \(error.localizedDescription)") } }
    }
}

private struct FollowEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var follow: InstagramFollow
    var body: some View {
        let people = model.store.rows(Person.self).filter { !$0.archived }.sorted { $0.fullName < $1.fullName }
        NavigationStack {
            Form {
                OutsideLink("Open @\(follow.handle)", "https://www.instagram.com/\(follow.handle)/")
                if follow.personId == nil, let match = InstagramLogic.suggestMatch(follow, in: people) { Button("Is this \(match.person.fullName)?") { follow.personId = match.person.id }.accessibilityHint("Links them") }
                Picker("Person", selection: $follow.personId) { Text("Not linked").tag(String?.none); ForEach(people) { Text($0.fullName).tag(String?.some($0.id)) } }.pickerStyle(.navigationLink)
                TextField("Category", text: Binding { follow.category ?? "" } set: { follow.category = $0.isEmpty ? nil : $0 })
                TextField("Note", text: Binding { follow.note ?? "" } set: { follow.note = $0.isEmpty ? nil : $0 }, axis: .vertical)
            }
            .navigationTitle(follow.displayName ?? "@\(follow.handle)").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { model.store.update(InstagramFollow.self, follow.id, [.personId: JSONValue(follow.personId), .category: JSONValue(follow.category), .note: JSONValue(follow.note)], summary: "Edit @\(follow.handle)"); dismiss() } }
            }
        }
    }
}
