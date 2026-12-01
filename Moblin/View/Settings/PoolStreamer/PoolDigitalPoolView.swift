import SwiftUI

// Pool Streamer: a DigitalPool tournament as a scoreboard source, the same way a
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

struct PoolDigitalPoolSections: View {
    @AppStorage("poolScoreboardDpEvent") private var event: String = ""
    @AppStorage("poolScoreboardDpFollow") private var follow: String = ""
    @State private var pasted: String = ""
    @State private var message: String = ""
    @State private var looking = false
    @State private var events: [PoolFollowEvent] = []
    @State private var details: PoolFollowDetails?
    @State private var loadingDetails = false

    private func loadEvents() {
        Task { @MainActor in
            let list: PoolFollowEvents? = await poolFollowGet("/api/follow/events")
            events = list?.events ?? []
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

    private func choose(event newEvent: String, follow newFollow: String = "") {
        event = newEvent
        follow = newFollow
        loadDetails()
    }

    private func readPasted() {
        let link = pasted.trim()
        pasted = ""
        guard !link.isEmpty else {
            return
        }
        looking = true
        message = ""
        Task { @MainActor in
            let answer = await poolFollowReadLink(link)
            looking = false
            guard let answer else {
                message = String(localized: "Couldn't check that link. Check the internet connection.")
                return
            }
            guard answer.ok, let found = answer.event else {
                message = answer.message ?? String(localized: "That isn't a DigitalPool tournament or match link.")
                return
            }
            guard answer.available == true else {
                message = String(localized: "That tournament can't be followed yet. Only tournaments set up for it can.")
                return
            }
            if let match = answer.match {
                choose(event: found, follow: "match:\(match.key)")
                message = String(localized: "Found the match. Follow it, or pick one of its players below.")
            } else {
                choose(event: found)
                message = String(localized: "Found the tournament. Pick who to follow below.")
            }
            loadEvents()
        }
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
                TextField("Paste a DigitalPool link", text: $pasted)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button {
                    readPasted()
                } label: {
                    if looking {
                        ProgressView()
                    } else {
                        Text("Find it")
                    }
                }
                .disabled(pasted.trim().isEmpty || looking)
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
            } footer: {
                if message.isEmpty {
                    Text("Paste the tournament's link, or the match link DigitalPool texts a player. A match link is used once to find the match and is not kept.")
                } else {
                    Text(message)
                }
            }
            .onAppear {
                loadEvents()
                loadDetails()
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
                    if !details.matches.isEmpty {
                        Section {
                            ForEach(details.matches) { match in
                                followRow(title: match.title(), value: "match:\(match.key)")
                            }
                        } header: {
                            Text("Follow a match")
                        } footer: {
                            Text("The matches being played now.")
                        }
                    }
                    if !details.players.isEmpty {
                        Section {
                            ForEach(details.players) { player in
                                followRow(title: player.name ?? player.id, value: "player:\(player.id)")
                            }
                        } header: {
                            Text("Follow a player")
                        } footer: {
                            Text("The scoreboard stays with this player all event, whichever table they play on.")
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
