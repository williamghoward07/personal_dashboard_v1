import Foundation

/// The gstack command bank: a fixed list, exported from lib/research/gstack-commands.ts.
public struct GstackBank: Codable, Sendable, Hashable {
    public struct Pack: Codable, Sendable, Hashable, Identifiable { public var id: String, label: String, blurb: String }
    public struct Command: Codable, Sendable, Hashable, Identifiable {
        public var name: String, pack: String, what: String, when: String, status: String, note: String?
        public var id: String { name }
    }
    public struct Source: Codable, Sendable, Hashable { public var repo: String, commit: String, reviewedOn: String }
    public var source: Source, packs: [Pack], statusLabels: [String: String], commands: [Command]

    public static let shared: GstackBank = {
        guard let url = Bundle.module.url(forResource: "gstack", withExtension: "json"), let data = try? Data(contentsOf: url),
              let bank = try? JSONDecoder().decode(GstackBank.self, from: data) else { return GstackBank(source: Source(repo: "", commit: "", reviewedOn: ""), packs: [], statusLabels: [:], commands: []) }
        return bank
    }()
}
