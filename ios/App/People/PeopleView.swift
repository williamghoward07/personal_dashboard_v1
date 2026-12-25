import SwiftUI
import StudyKit

struct PeopleView: View {
    private enum Sheet: Identifiable { case person, conversation; var id: Self { self } }
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var tag: String?
    @State private var sheet: Sheet?

    var body: some View {
        let store = model.store, people = store.rows(Person.self), tags = PeopleLogic.allTags(people.filter { !$0.archived })
        let shown = PeopleLogic.directory(people, query: query, tag: tag).sorted { $0.fullName.localizedCaseInsensitiveCompare($1.fullName) == .orderedAscending }
        List {
            let open = PeopleLogic.openFollowUps(store.rows(FollowUp.self))
            if query.isEmpty, tag == nil {
                if !open.isEmpty { Section("Follow up") { ForEach(open.prefix(5)) { FollowUpRow(followUp: $0) }; if open.count > 5 { DisclosureGroup("\(open.count - 5) more") { ForEach(open.dropFirst(5)) { FollowUpRow(followUp: $0) } } } } }
                Section {
                    NavigationLink(value: Route.places) { Label("Places", systemImage: "mappin.and.ellipse") }
                    NavigationLink(value: Route.follows) { Label("Instagram follows", systemImage: "camera") }
                }
            }
            Section {
                if !tags.isEmpty { Picker("Tag", selection: $tag) { Text("Everyone").tag(String?.none); ForEach(tags, id: \.self) { Text($0).tag(String?.some($0)) } } }
                ForEach(shown) { p in NavigationLink(value: Route.person(p.id)) { Label { RowText(p.fullName, [p.jobTitle, p.company].compactMap { $0 }.joined(separator: ", ")) } icon: { Initials(name: p.fullName) } } }
                if shown.isEmpty { people.isEmpty ? EmptyNote("No people yet", "person.2", "Add someone after you meet them, with how you met.") : EmptyNote("No match", "magnifyingglass", "Nobody matches that.") }
            } header: { Text("People") }
        }
        .studyList().syncsOnPull(model).searchable(text: $query, prompt: "Name, company or how you met")
        .navigationTitle("People").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Menu("Add", systemImage: "plus") {
                Button("New person", systemImage: "person.badge.plus") { sheet = .person }
                Button("Log a conversation", systemImage: "bubble.left.and.bubble.right") { sheet = .conversation }.disabled(people.isEmpty)
                Button("Update from Google Contacts", systemImage: "arrow.triangle.2.circlepath") { Task { model.say("Updating from Google…"); do { try await store.syncGoogleContacts(); model.say("Google Contacts are up to date") } catch { model.say("Couldn't update: \(error.localizedDescription)") } } }
            }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .person: PersonEditor(person: Person(fullName: ""))
            case .conversation: ConversationEditor(interaction: Interaction(channel: "in_person", occurredAt: Instant.now(), summary: ""), people: [])
            }
        }
    }
}

struct Initials: View {
    let name: String
    var body: some View { Text(PeopleLogic.initials(name)).font(.footnote.weight(.semibold)).foregroundStyle(Theme.accent).frame(width: 34, height: 34).background(Theme.accent.opacity(0.14), in: .circle).dynamicTypeSize(...DynamicTypeSize.xLarge).accessibilityHidden(true) }
}

struct PersonDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var editing = false
    @State private var logging = false
    @State private var deleting = false
    @State private var followUp = ""
    @State private var due = false
    @State private var dueOn = Date()

    var body: some View {
        let store = model.store
        if let p = store.row(Person.self, id) {
            let talks = PeopleLogic.interactions(for: id, links: store.rows(InteractionPerson.self), interactions: store.rows(Interaction.self)).sorted { $0.occurredAt > $1.occurredAt }
            let follows = store.rows(FollowUp.self), closed = PeopleLogic.closedFollowUps(follows, personId: id)
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(p.fullName).font(.title2.bold())
                        let work = [p.jobTitle, p.company].compactMap { $0 }.joined(separator: ", ")
                        if !work.isEmpty { Text(work).foregroundStyle(Theme.secondary) }
                        if !p.tags.isEmpty { FlowRow { ForEach(p.tags, id: \.self) { Tag($0) } } }
                    }
                    if let phone = p.phone, let digits = Optional(phone.filter { $0.isNumber || $0 == "+" }), !digits.isEmpty {
                        Link(destination: URL(string: "tel:\(digits)")!) { Label(phone, systemImage: "phone") }.accessibilityLabel("Call \(phone)")
                        Link(destination: URL(string: "sms:\(digits)")!) { Label("Message", systemImage: "message") }
                    }
                    if let email = p.email, let url = URL(string: "mailto:\(email)") { Link(destination: url) { Label(email, systemImage: "envelope") }.accessibilityLabel("Email \(email)") }
                    if let link = p.linkedinUrl { OutsideLink("LinkedIn", LinkLogic.normalize(link) ?? link) }
                }
                Section("Follow up") {
                    ForEach(PeopleLogic.openFollowUps(follows, personId: id)) { FollowUpRow(followUp: $0) }
                    TextField("Bring up next time", text: $followUp).submitLabel(.done).onSubmit(addFollowUp)
                    if !followUp.isEmpty { Toggle("Remind me on a day", isOn: $due); if due { DatePicker("Day", selection: $dueOn, displayedComponents: .date) }; Button("Add", action: addFollowUp) }
                    if !closed.isEmpty { DisclosureGroup("Done (\(closed.count))") { ForEach(closed) { FollowUpRow(followUp: $0) } } }
                }
                Section("Conversations") {
                    Button("Log a conversation", systemImage: "plus") { logging = true }
                    ForEach(talks) { t in NavigationLink(value: Route.conversation(t.id)) { RowText(t.title ?? t.summary, "\(PeopleLogic.formatDate(t.occurredAt)) · \(PeopleLogic.channelLabel(t.channel))") } }
                }
                if p.howWeMet != nil || p.birthday != nil || p.notes != nil {
                    Section("About") {
                        if let met = p.howWeMet { VStack(alignment: .leading) { Text("How you met").font(.subheadline).foregroundStyle(Theme.secondary); Text(met) } }
                        if let day = p.birthday { LabeledContent("Birthday", value: PeopleLogic.formatDate(day)) }
                        if let notes = p.notes { Text(notes).textSelection(.enabled) }
                    }
                }
                let handles = store.rows(InstagramFollow.self).filter { $0.personId == id }
                if !handles.isEmpty { Section("Instagram") { ForEach(handles) { OutsideLink("@\($0.handle)", "https://www.instagram.com/\($0.handle)/") } } }
                Button("Delete person", role: .destructive) { deleting = true }
            }
            .studyList().navigationTitle(p.fullName).navigationBarTitleDisplayMode(.inline).toolbar { Button("Edit") { editing = true } }
            .sheet(isPresented: $editing) { PersonEditor(person: p) }
            .sheet(isPresented: $logging) { ConversationEditor(interaction: Interaction(channel: "in_person", occurredAt: Instant.now(), summary: ""), people: [id]) }
            .confirmationDialog("Delete \(p.fullName)?", isPresented: $deleting, titleVisibility: .visible) { Button("Delete person", role: .destructive) { store.delete(Person.self, id, summary: "Delete \(p.fullName)"); dismiss() } } message: { Text("Their follow-ups go too. This can't be undone.") }
        } else { EmptyNote("This person has gone", "person", "They may have been deleted on another device.") }
    }
    private func addFollowUp() { if model.store.addFollowUp(followUp, person: id, dueDate: due ? LondonDay.key(dueOn) : nil) != nil { followUp = ""; due = false } }
}

struct PersonEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var person: Person
    var onSaved: () -> Void = {}
    @State private var note = ""
    @State private var tags = ""
    @State private var found: Person?

    var body: some View {
        let isNew = model.store.row(Person.self, person.id) == nil
        NavigationStack {
            Form {
                if isNew {
                    Section {
                        TextField("Met Priya at the careers fair, works at Arup…", text: $note, axis: .vertical)
                        if !note.isEmpty { WorkButton("Fill in the form from this") { try await fill() } }
                    } header: { Text("From a note") } footer: { Text("Optional. This uses AI, and you check the form before saving.") }
                }
                if let found { Section { Text("You may already have \(found.fullName).").foregroundStyle(Theme.warning); Button("Update them instead") { merge(into: found) } } }
                Section {
                    TextField("Name", text: $person.fullName).textContentType(.name).textInputAutocapitalization(.words)
                    text("Job title", \.jobTitle); text("Company", \.company)
                    text("Phone", \.phone).keyboardType(.phonePad); text("Email", \.email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                    text("LinkedIn", \.linkedinUrl).keyboardType(.URL).textInputAutocapitalization(.never)
                }
                Section { text("How you met", \.howWeMet); text("Notes", \.notes); TextField("Tags, separated by commas", text: $tags).textInputAutocapitalization(.never) }
                Section {
                    Toggle("Birthday", isOn: Binding { person.birthday != nil } set: { person.birthday = $0 ? "2005-01-01" : nil })
                    if person.birthday != nil { DatePicker("Date", selection: Binding { person.birthday.flatMap(LondonDay.start) ?? Date() } set: { person.birthday = LondonDay.key($0) }, displayedComponents: .date).environment(\.timeZone, LondonDay.zone) }
                }
                if person.googleResourceName != nil { Text("Linked to Google Contacts. Your changes are sent there too.").font(.footnote).foregroundStyle(Theme.secondary) }
            }
            .navigationTitle(isNew ? "New person" : "Edit person").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { person.tags = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }; model.store.savePerson(person); onSaved(); dismiss() }.disabled(person.fullName.trimmingCharacters(in: .whitespaces).isEmpty) }
            }
            .onAppear { if tags.isEmpty { tags = person.tags.joined(separator: ", ") } }
        }
    }
    private func text(_ label: String, _ path: WritableKeyPath<Person, String?>) -> some View { TextField(label, text: Binding { person[keyPath: path] ?? "" } set: { person[keyPath: path] = $0.isEmpty ? nil : $0 }, axis: .vertical) }
    private func fill() async throws {
        let result = try await model.store.extractPerson(note)
        if let p = result.person { person.fill(from: p); tags = person.tags.joined(separator: ", ") }
        if person.fullName.isEmpty { person.fullName = model.store.row(Person.self, result.personMatch?.id)?.fullName ?? "" }
        found = model.store.row(Person.self, result.personMatch?.id)
    }
    private func merge(into other: Person) { let typed = person; person = other; person.fill(from: .init(email: typed.email, phone: typed.phone, company: typed.company, jobTitle: typed.jobTitle, howWeMet: typed.howWeMet, notes: typed.notes, tags: typed.tags)); tags = person.tags.joined(separator: ", "); found = nil }
}

extension Person {
    /// Takes what was found, adding to notes and tags rather than replacing them.
    mutating func fill(from p: CaptureExtractedPerson) {
        if let v = p.fullName, !v.isEmpty { fullName = v }
        email = p.email ?? email; phone = p.phone ?? phone; company = p.company ?? company; jobTitle = p.jobTitle ?? jobTitle; howWeMet = p.howWeMet ?? howWeMet
        if let v = p.notes, !v.isEmpty, notes?.contains(v) != true { notes = [notes, v].compactMap { $0 }.joined(separator: "\n") }
        tags += (p.tags ?? []).filter { !tags.contains($0) }
    }
}

struct ConversationDetail: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let id: String
    @State private var editing = false
    @State private var deleting = false
    var body: some View {
        let store = model.store
        if let t = store.row(Interaction.self, id) {
            let who = PeopleLogic.people(for: id, links: store.rows(InteractionPerson.self), people: store.rows(Person.self))
            List {
                Section {
                    if let title = t.title { Text(title).font(.title3.bold()) }
                    Text("\(PeopleLogic.formatDate(t.occurredAt)) · \(PeopleLogic.channelLabel(t.channel))").foregroundStyle(Theme.secondary)
                    if let place = store.row(Place.self, t.placeId) { Label(place.name, systemImage: "mappin.and.ellipse") }
                    Text(t.summary).textSelection(.enabled)
                }
                Section("With") { ForEach(who) { p in NavigationLink(value: Route.person(p.id)) { Text(p.fullName) } } }
                let notes = store.rows(FollowUp.self).filter { $0.interactionId == id }
                if !notes.isEmpty { Section("Follow up") { ForEach(notes) { FollowUpRow(followUp: $0) } } }
                Button("Delete conversation", role: .destructive) { deleting = true }
            }
            .studyList().navigationTitle("Conversation").navigationBarTitleDisplayMode(.inline).toolbar { Button("Edit") { editing = true } }
            .sheet(isPresented: $editing) { ConversationEditor(interaction: t, people: Set(who.map(\.id)), followUp: { let notes = Set(store.rows(FollowUp.self).filter { $0.interactionId == id }.map(\.note)); return notes.count == 1 ? notes.first! : "" }(), mixedNotes: Set(store.rows(FollowUp.self).filter { $0.interactionId == id }.map(\.note)).count > 1) }
            .confirmationDialog("Delete this conversation?", isPresented: $deleting, titleVisibility: .visible) { Button("Delete", role: .destructive) { store.delete(Interaction.self, id, summary: "Delete conversation"); dismiss() } }
        } else { EmptyNote("This conversation has gone", "bubble.left", "It may have been deleted on another device.") }
    }
}

struct ConversationEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State var interaction: Interaction
    @State var people: Set<String>
    @State var followUp = ""
    /// People here have different follow-ups, so this form leaves them alone.
    var mixedNotes = false
    var onSaved: () -> Void = {}
    @State private var choosing = false
    @State private var query = ""

    var body: some View {
        let all = PeopleLogic.directory(model.store.rows(Person.self), query: query).sorted { $0.fullName < $1.fullName }
        NavigationStack {
            Form {
                Section("With") {
                    ForEach(model.store.rows(Person.self).filter { people.contains($0.id) }) { p in HStack { Text(p.fullName); Spacer(); Button("Remove \(p.fullName)", systemImage: "xmark.circle.fill") { people.remove(p.id) }.labelStyle(.iconOnly).foregroundStyle(Theme.secondary).buttonStyle(.borderless) } }
                    Button(people.isEmpty ? "Choose people" : "Add someone", systemImage: "plus") { choosing = true }
                }
                Section {
                    TextField("What did you talk about?", text: $interaction.summary, axis: .vertical).lineLimit(3...10)
                    TextField("Title (optional)", text: Binding { interaction.title ?? "" } set: { interaction.title = $0.isEmpty ? nil : $0 })
                    if mixedNotes { Text("Each person has their own follow-up. Edit those on their page.").font(.subheadline).foregroundStyle(Theme.secondary) } else { TextField("Bring up next time (optional)", text: $followUp, axis: .vertical) }
                }
                Section {
                    Picker("How", selection: $interaction.channel) { ForEach(PeopleLogic.channels, id: \.value) { Text($0.label).tag($0.value) } }
                    DatePicker("When", selection: Binding { Instant.parse(interaction.occurredAt) ?? Date() } set: { interaction.occurredAt = Instant.string($0) })
                    Picker("Where", selection: $interaction.placeId) { Text("Not set").tag(String?.none); ForEach(model.store.rows(Place.self).sorted { $0.name < $1.name }) { Text($0.name).tag(String?.some($0.id)) } }
                }
            }
            .navigationTitle("Conversation").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { model.store.saveInteraction(interaction, people: Array(people), followUp: followUp, keepFollowUps: mixedNotes); onSaved(); dismiss() }.disabled(people.isEmpty || interaction.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
            }
            .navigationDestination(isPresented: $choosing) {
                List(all) { p in Button { if people.contains(p.id) { people.remove(p.id) } else { people.insert(p.id) } } label: { HStack { RowText(p.fullName, p.company); Spacer(); if people.contains(p.id) { Image(systemName: "checkmark").foregroundStyle(Theme.accent) } } }.accessibilityAddTraits(people.contains(p.id) ? .isSelected : []) }
                    .studyList().searchable(text: $query).navigationTitle("Who?")
            }
        }
    }
}

/// A person or conversation found by Capture, opened in the normal form so it's checked before saving.
struct PersonDraftSheet: View {
    @Environment(AppModel.self) private var model
    let draft: PersonDraft
    let onSaved: (String) -> Void
    var body: some View {
        let d = draft.draft, match = model.store.row(Person.self, d.personMatch?.id)
        if d.kind == .logInteraction, let talk = d.interaction {
            ConversationEditor(interaction: Interaction(channel: PeopleLogic.channels.contains { $0.value == talk.channel } ? talk.channel! : "in_person", occurredAt: when(talk.occurredAt), summary: talk.summary),
                               people: match.map { [$0.id] } ?? [], followUp: talk.followUp ?? "") { onSaved(draft.id) }
        } else { PersonEditor(person: filled(d.kind == .updatePerson ? match : nil, d)) { onSaved(draft.id) } }
    }
    private func filled(_ match: Person?, _ d: CaptureDraft) -> Person { var p = match ?? Person(fullName: ""); if let found = d.person { p.fill(from: found) }; return p }
    private func when(_ value: String?) -> String { guard let value else { return Instant.now() }; return Instant.parse(value) != nil ? value : LondonDay.date(value, "12:00").map(Instant.string) ?? Instant.now() }
}
