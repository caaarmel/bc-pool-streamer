import SwiftUI

// Pool Streamer: a DigitalPool or CueScore tournament as a scoreboard source, the same way a
// Billiards Collective bracket works: pick the tournament (or paste its link, or
// the match link a player is texted), then follow a player, a match or a table.
// The scoreboard itself is drawn by our own follow page from DigitalPool's scores.

private let poolFollowBaseUrl = "https://stream.billiardscollective.com"

struct PoolFollowEvent: Codable, Identifiable {
    let event: String
    let name: String?

    var id: String {
        event
    }
}

private struct PoolFollowEvents: Codable {
    let events: [PoolFollowEvent]
}

struct PoolFollowItem: Codable, Identifiable {
    let id: String
    let name: String?
    let label: String?
}

struct PoolFollowMatch: Codable, Identifiable {
    let key: String
    let players: [PoolFollowItem]
    let table: PoolFollowItem?

    var id: String {
        key
    }

    func title() -> String {
        let names = players.compactMap(\.name).joined(separator: " v ")
        if let label = table?.label, !label.isEmpty {
            return "\(names) · \(label)"
        }
        return names
    }
}

struct PoolFollowDetails: Codable {
    let loaded: Bool
    let error: String?
    let tables: [PoolFollowItem]
    let players: [PoolFollowItem]
    let matches: [PoolFollowMatch]
}

private struct PoolFollowLinkAnswer: Codable {
    struct Match: Codable {
        let key: String
    }

    let ok: Bool
    let kind: String?
    let event: String?
    let available: Bool?
    let name: String?
    let message: String?
    let match: Match?
}

// follow is "player:<id>", "match:<key>" or "table:<id>".
func makePoolFollowUrl(event: String, follow: String) -> String? {
    let parts = follow.split(separator: ":", maxSplits: 1).map(String.init)
    guard !event.isEmpty, parts.count == 2, ["player", "match", "table"].contains(parts[0]), !parts[1].isEmpty,
          var components = URLComponents(string: "\(poolFollowBaseUrl)/overlay/follow")
    else {
        return nil
    }
    components.queryItems = [URLQueryItem(name: "event", value: event), URLQueryItem(name: parts[0], value: parts[1])]
    return components.string
}

private func poolFollowGet<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async -> T? {
    guard var components = URLComponents(string: "\(poolFollowBaseUrl)\(path)") else {
        return nil
    }
    if !query.isEmpty {
        components.queryItems = query
    }
    guard let url = components.url else {
        return nil
    }
    var request = URLRequest(url: url)
    request.timeoutInterval = 12
    guard let (data, response) = try? await URLSession.shared.data(for: request),
          (response as? HTTPURLResponse)?.statusCode == 200
    else {
        return nil
    }
    return try? JSONDecoder().decode(T.self, from: data)
}

// What a pasted link is. A match link is a scoring link, so it goes out once in
// the body of this request and is kept nowhere.
private func poolFollowReadLink(_ link: String) async -> PoolFollowLinkAnswer? {
    guard let url = URL(string: "\(poolFollowBaseUrl)/api/follow/link"),
          let body = try? JSONEncoder().encode(["link": link])
    else {
        return nil
    }
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.httpBody = body
    request.timeoutInterval = 15
    guard let (data, _) = try? await URLSession.shared.data(for: request) else {
        return nil
    }
    return try? JSONDecoder().decode(PoolFollowLinkAnswer.self, from: data)
}

enum PoolFollowLinkResult {
    case found(event: String, follow: String)
    case notAvailable
    case notRecognised(String?)
    case failed
}

// What a pasted or shared link is, for any scorekeeper the follow page reads.
func poolFollowResolveLink(_ link: String) async -> PoolFollowLinkResult {
    guard let answer = await poolFollowReadLink(link) else {
        return .failed
    }
    guard answer.ok, let event = answer.event else {
        return .notRecognised(answer.message)
    }
    guard answer.available == true else {
        return .notAvailable
    }
    if let match = answer.match {
        return .found(event: event, follow: "match:\(match.key)")
    }
    return .found(event: event, follow: "")
}

// One scorekeeper's tournaments. DigitalPool and CueScore are different
// organisations, so each is its own choice with its own list and its own pick.
struct PoolFollowSections: View {
    // "digitalpool" or "cuescore": the start of the event references it shows
    let scorekeeper: String
    @AppStorage private var event: String
    @AppStorage private var follow: String

    init(scorekeeper: String, eventKey: String, followKey: String) {
        self.scorekeeper = scorekeeper
        _event = AppStorage(wrappedValue: "", eventKey)
        _follow = AppStorage(wrappedValue: "", followKey)
    }
    @State private var nameFilter: String = ""
    @State private var events: [PoolFollowEvent] = []
    @State private var details: PoolFollowDetails?
    @State private var loadingDetails = false

    private func loadEvents() {
        Task { @MainActor in
            let list: PoolFollowEvents? = await poolFollowGet("/api/follow/events")
            events = (list?.events ?? []).filter { $0.event.hasPrefix("\(scorekeeper):") }
        }
    }

    private func loadDetails() {
        details = nil
        let wanted = event
        guard !wanted.isEmpty else {
            return
        }
        loadingDetails = true
        Task { @MainActor in
            // the server fetches a tournament the first time someone asks for it
            for _ in 0 ..< 8 {
                let answer: PoolFollowDetails? = await poolFollowGet("/api/follow/event",
                                                                     query: [URLQueryItem(name: "event", value: wanted)])
                guard wanted == event else {
                    return
                }
                if let answer, answer.loaded || answer.error != nil {
                    details = answer
                    break
                }
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }
            loadingDetails = false
        }
    }

    private func choose(event newEvent: String) {
        follow = ""
        event = newEvent
    }

    private func shownPlayers(_ players: [PoolFollowItem]) -> [PoolFollowItem] {
        let wanted = nameFilter.trim().lowercased()
        guard !wanted.isEmpty else {
            return players
        }
        return players.filter { ($0.name ?? "").lowercased().contains(wanted) }
    }

    private func followRow(title: String, value: String) -> some View {
        Button {
            follow = value
        } label: {
            HStack {
                Text(title)
                    .foregroundStyle(.primary)
                Spacer()
                if follow == value {
                    Image(systemName: "checkmark")
                }
            }
        }
    }

    var body: some View {
        Group {
            Section {
                ForEach(events) { item in
                    Button {
                        if item.event != event {
                            choose(event: item.event)
                        }
                    } label: {
                        HStack {
                            Text(item.name ?? item.event)
                                .foregroundStyle(.primary)
                            Spacer()
                            if item.event == event {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } header: {
                Text("Which tournament")
            }
            .onAppear {
                loadEvents()
                loadDetails()
            }
            .onChange(of: event) { _ in
                nameFilter = ""
                loadDetails()
                loadEvents()
            }
            if !event.isEmpty {
                if let details {
                    if let error = details.error, !details.loaded {
                        Section {
                            Text(error)
                            Button("Try again") {
                                loadDetails()
                            }
                        }
                    }
                    if !details.players.isEmpty {
                        Section {
                            if details.players.count > 8 {
                                TextField("Find your name", text: $nameFilter)
                                    .autocorrectionDisabled()
                            }
                            ForEach(shownPlayers(details.players)) { player in
                                followRow(title: player.name ?? player.id, value: "player:\(player.id)")
                            }
                        } header: {
                            Text("Which one is you?")
                        } footer: {
                            Text("The scoreboard stays with this player all event, whichever table they play on.")
                        }
                    }
                    if !details.matches.isEmpty {
                        Section {
                            ForEach(details.matches) { match in
                                followRow(title: match.title(), value: "match:\(match.key)")
                            }
                        } header: {
                            Text("Or follow a match")
                        } footer: {
                            Text("The matches being played now.")
                        }
                    }
                    if !details.tables.isEmpty {
                        Section {
                            ForEach(details.tables) { table in
                                followRow(title: table.label ?? table.id, value: "table:\(table.id)")
                            }
                        } header: {
                            Text("Or follow a table")
                        } footer: {
                            Text("For a camera that stays on one table.")
                        }
                    }
                } else if loadingDetails {
                    Section {
                        HCenter {
                            ProgressView()
                        }
                    }
                } else {
                    Section {
                        Text("Couldn't get the tournament. Check the internet connection.")
                        Button("Try again") {
                            loadDetails()
                        }
                    }
                }
            }
        }
    }
}
