import SwiftUI

// Pool Streamer: one plain screen for putting a scoreboard on the stream.
// It keeps a single Browser widget and adds it to every scene, so the
// streamer never has to open Scenes or Widgets.

private let poolScoreboardWidgetName = "Pool Streamer scoreboard"

enum PoolScoreboardSource: String, CaseIterable {
    case none = "No scoreboard"
    case bcBracket = "Billiards Collective bracket"
    case digitalPool = "DigitalPool tournament"
    case cueScore = "CueScore tournament"
    case centex = "CenTex Pool Tour"
    case upl = "UPL San Antonio"
    case trinity = "Quick Courier (Trinity)"
    case rackEm = "Rack Em App table"
    case link = "Any other link"
}

private let poolBracketBaseUrl = "https://tournaments.billiardscollective.com"

struct PoolBracketEvent: Codable, Identifiable {
    let slug: String
    let name: String
    let date: String?
    let venue: String?

    var id: String {
        slug
    }

    func details() -> String {
        [date, venue].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

private struct PoolBracketEvents: Codable {
    let events: [PoolBracketEvent]
}

private func isValidPoolBracketSlug(_ slug: String) -> Bool {
    !slug.isEmpty && slug.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
}

struct PoolBracketTeam: Codable, Identifiable {
    let id: String
    let name: String
}

struct PoolBracketTable: Codable, Identifiable {
    let id: String
    let label: String
}

struct PoolBracketDetails: Codable {
    let teams: [PoolBracketTeam]
    let tables: [PoolBracketTable]
}

// An event's teams and tables, from the bracket's public event view.
private func loadPoolBracketDetails(slug: String) async -> PoolBracketDetails? {
    guard isValidPoolBracketSlug(slug), let url = URL(string: "\(poolBracketBaseUrl)/api/e/\(slug)") else {
        return nil
    }
    var request = URLRequest(url: url)
    request.timeoutInterval = 10
    guard let (data, response) = try? await URLSession.shared.data(for: request),
          (response as? HTTPURLResponse)?.statusCode == 200,
          let details = try? JSONDecoder().decode(PoolBracketDetails.self, from: data)
    else {
        return nil
    }
    return PoolBracketDetails(teams: details.teams.filter { isValidPoolBracketSlug($0.id) },
                              tables: details.tables.filter { isValidPoolBracketTableLabel($0.label) })
}

private func isValidPoolBracketTableLabel(_ label: String) -> Bool {
    !label.isEmpty && label.count <= 12 && !label.contains(",") && !label.contains(":")
}

// The events that are on, from the bracket's own public list.
private func loadPoolBracketEvents() async -> [PoolBracketEvent]? {
    guard let url = URL(string: "\(poolBracketBaseUrl)/api/events") else {
        return nil
    }
    var request = URLRequest(url: url)
    request.timeoutInterval = 10
    guard let (data, response) = try? await URLSession.shared.data(for: request),
          (response as? HTTPURLResponse)?.statusCode == 200,
          let list = try? JSONDecoder().decode(PoolBracketEvents.self, from: data)
    else {
        return nil
    }
    return list.events.filter { isValidPoolBracketSlug($0.slug) }
}

func makePoolScoreboardUrl(source: PoolScoreboardSource,
                           table: Int,
                           bracketSlug: String,
                           bracketFollow: String,
                           portraitPlace: String = "",
                           digitalPoolEvent: String = "",
                           digitalPoolFollow: String = "",
                           trinityTable: String,
                           rackEmCode: String,
                           link: String) -> String?
{
    switch source {
    case .none:
        return ""
    case .bcBracket:
        guard isValidPoolBracketSlug(bracketSlug) else {
            return nil
        }
        // bracketFollow is "" for the stream tables, "team:<team id>" or
        // "tables:<table label>", matching the bracket's ?team= and ?tables= links.
        // portraitPlace is "at=..&side=..&size=..": where the scoreboard sits on a tall picture.
        let parts = bracketFollow.split(separator: ":", maxSplits: 1).map(String.init)
        let base = "\(poolBracketBaseUrl)/\(bracketSlug)/overlay"
        var query: [String] = []
        if parts.count == 2, parts[0] == "team", isValidPoolBracketSlug(parts[1]) {
            query.append("team=\(parts[1])")
        } else if parts.count == 2, parts[0] == "tables", isValidPoolBracketTableLabel(parts[1]),
                  let label = parts[1].addingPercentEncoding(withAllowedCharacters: .alphanumerics)
        {
            query.append("tables=\(label)")
        }
        if !portraitPlace.isEmpty {
            query.append(portraitPlace)
        }
        return query.isEmpty ? base : "\(base)?\(query.joined(separator: "&"))"
    case .digitalPool, .cueScore:
        guard let url = makePoolFollowUrl(event: digitalPoolEvent, follow: digitalPoolFollow) else {
            return nil
        }
        return portraitPlace.isEmpty ? url : "\(url)&\(portraitPlace)"
    case .centex:
        return table == 1
            ? "https://overlay.centexpooltour.com/"
            : "https://streamdeck.centexpooltour.com/overlay/\(table)"
    case .upl:
        return table == 1
            ? "https://overlay.ultimatepoolsanantonio.com/"
            : "https://streamdeck.ultimatepoolsanantonio.com/overlay/\(table)"
    case .trinity:
        guard let number = Int(trinityTable.trim()), number > 0 else {
            return nil
        }
        return "https://trinity.billiardscollective.com/overlay/\(number)"
    case .rackEm:
        let code = rackEmCode.trim()
        guard !code.isEmpty, code.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else {
            return nil
        }
        return "https://www.rackemapp.com/stream/2.0/\(code)"
    case .link:
        let link = link.trim()
        guard isValidHttpUrl(url: link) == nil else {
            return nil
        }
        return link
    }
}

extension Model {
    func poolScoreboardWidget() -> SettingsWidget? {
        database.widgets.first { $0.type == .browser && $0.name == poolScoreboardWidgetName }
    }

    func poolScoreboardUrl() -> String {
        guard let widget = poolScoreboardWidget(),
              database.scenes.contains(where: { scene in
                  scene.widgets.contains { $0.widgetId == widget.id }
              })
        else {
            return ""
        }
        return widget.browser.url
    }

    // Scoreboards are drawn wide (1920 x 1080). On a portrait stream the page gets a
    // tall frame instead, and a scoreboard with a tall layout of its own uses it.
    private func sizePoolScoreboard(widget: SettingsWidget) {
        widget.browser.width = stream.portrait ? 1080 : 1920
        widget.browser.height = stream.portrait ? 1920 : 1080
    }

    // Pool Streamer: Portrait means a real vertical stream, not only a turned screen.
    func togglePoolStreamPortrait() {
        guard !isLive, !isRecording else {
            makeErrorToast(title: String(localized: "Stop the stream before turning it"))
            return
        }
        stream.portrait.toggle()
        database.portrait = false
        if let widget = poolScoreboardWidget() {
            sizePoolScoreboard(widget: widget)
        }
        setCurrentStream(stream: stream)
        reloadStream()
        resetSelectedScene(changeScene: false)
        updateOrientation()
        updateOrientationLock()
        setQuickButton(type: .portrait, isOn: stream.portrait)
    }

    func setPoolScoreboard(url: String) {
        if url.isEmpty {
            if let widget = poolScoreboardWidget() {
                for scene in database.scenes {
                    scene.widgets.removeAll { $0.widgetId == widget.id }
                }
            }
        } else {
            let widget: SettingsWidget
            if let existing = poolScoreboardWidget() {
                widget = existing
            } else {
                widget = SettingsWidget(name: poolScoreboardWidgetName)
                widget.type = .browser
                widget.browser.baseFps = 10
                database.widgets.append(widget)
            }
            sizePoolScoreboard(widget: widget)
            widget.browser.url = url
            widget.enabled = true
            for scene in database.scenes where !scene.widgets.contains(where: { $0.widgetId == widget.id }) {
                scene.widgets.append(SettingsSceneWidget(widget: widget))
            }
        }
        resetSelectedScene(changeScene: false, attachCamera: false)
    }
}

private enum PoolBracketEventsState {
    case loading
    case loaded
    case failed
}

// The scoreboards that understand the placement choices: our bracket's and our
// follow page for DigitalPool.
private let poolScoreboardPlacementHosts = ["tournaments.billiardscollective.com", "stream.billiardscollective.com"]

// Where the scoreboard sits on a portrait stream. Fixed choices, so they can go
// straight into a link and a script.
struct PoolScoreboardPlacement: Equatable {
    static let ats = ["top", "upper", "middle", "lower", "bottom"]
    static let sides = ["left", "center", "right"]
    static let sizes = ["s", "m", "l"]
    var at: String
    var side: String
    var size: String

    func isValid() -> Bool {
        Self.ats.contains(at) && Self.sides.contains(side) && Self.sizes.contains(size)
    }
}

extension Model {
    // Move the scoreboard now, while the streamer watches, and remember the spot in its link.
    func setPoolScoreboardPlacement(_ placement: PoolScoreboardPlacement) {
        guard placement.isValid(),
              let widget = poolScoreboardWidget(),
              var components = URLComponents(string: widget.browser.url),
              let host = components.host,
              poolScoreboardPlacementHosts.contains(host)
        else {
            return
        }
        var items = (components.queryItems ?? []).filter { !["at", "side", "size"].contains($0.name) }
        items.append(URLQueryItem(name: "at", value: placement.at))
        items.append(URLQueryItem(name: "side", value: placement.side))
        items.append(URLQueryItem(name: "size", value: placement.size))
        components.queryItems = items
        guard let url = components.string else {
            return
        }
        widget.browser.url = url
        let link = url.replacingOccurrences(of: "\\", with: "%5C").replacingOccurrences(of: "'", with: "%27")
        let script = """
        if (window.bcPlace) { window.bcPlace('\(placement.at)', '\(placement.side)', '\(placement.size)'); } \
        else { location.replace('\(link)'); }
        """
        browserEffects[widget.id]?.webView.evaluateJavaScript(script)
    }
}

// The three placement choices, used on the camera screen and in Settings.
struct PoolScoreboardPlacementView: View {
    let model: Model
    @AppStorage("poolScoreboardPortraitAt") private var portraitAt: String = "top"
    @AppStorage("poolScoreboardPortraitSide") private var portraitSide: String = "left"
    @AppStorage("poolScoreboardPortraitSize") private var portraitSize: String = "m"

    private func apply() {
        model.setPoolScoreboardPlacement(.init(at: portraitAt, side: portraitSide, size: portraitSize))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Where it sits")
                .font(.headline)
            Picker("Up or down", selection: $portraitAt) {
                Text("Top").tag("top")
                Text("Upper").tag("upper")
                Text("Lower").tag("lower")
                Text("Bottom").tag("bottom")
            }
            .pickerStyle(.segmented)
            Picker("Side", selection: $portraitSide) {
                Text("Left").tag("left")
                Text("Middle").tag("center")
                Text("Right").tag("right")
            }
            .pickerStyle(.segmented)
            Picker("Size", selection: $portraitSize) {
                Text("Small").tag("s")
                Text("Medium").tag("m")
                Text("Large").tag("l")
            }
            .pickerStyle(.segmented)
        }
        .onAppear {
            // the dead centre of the picture is never where a scoreboard belongs
            if portraitAt == "middle" {
                portraitAt = "upper"
            }
        }
        .onChange(of: portraitAt) { _ in apply() }
        .onChange(of: portraitSide) { _ in apply() }
        .onChange(of: portraitSize) { _ in apply() }
    }
}

// A link shared to the app from the share sheet (poolstreamer://share?link=...).
// Held only until the Score screen has taken it.
@MainActor
final class PoolSharedLink: ObservableObject {
    static let shared = PoolSharedLink()
    @Published var link: String?

    func take(from urls: [URL]) -> Bool {
        for url in urls where url.scheme == "poolstreamer" {
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if url.host == "share", let value = items.first(where: { $0.name == "link" })?.value, !value.isEmpty {
                link = value
            } else {
                takeSaved()
            }
            return true
        }
        return false
    }

    // The share sheet leaves the link in storage the app and its share piece both
    // reach. Take it once, and only while it is fresh.
    func takeSaved() {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "PoolStreamerAppGroup") as? String,
              let defaults = UserDefaults(suiteName: group),
              let saved = defaults.string(forKey: "sharedLink"), !saved.isEmpty
        else {
            return
        }
        let age = Date().timeIntervalSince1970 - defaults.double(forKey: "sharedLinkAt")
        defaults.removeObject(forKey: "sharedLink")
        defaults.removeObject(forKey: "sharedLinkAt")
        if age < 600 {
            link = saved
        }
    }
}

// The button beside the gear on the camera screen.
struct PoolScoreboardButton: View {
    let model: Model
    @State private var presenting = false
    @ObservedObject private var sharedLink = PoolSharedLink.shared

    var body: some View {
        Button {
            presenting.toggle()
        } label: {
            // The heart of the app, so it does not look like the other round buttons:
            // filled in Billiards Collective chalk, with its name under it.
            VStack(spacing: 1) {
                Image(systemName: "123.rectangle.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: controlBarButtonSize, height: controlBarButtonSize)
                    .background(Circle().fill(Color(red: 0, green: 0.655, blue: 0.71)))
                    // the brand's rule: what sits on chalk is black, never white
                    .foregroundStyle(Color(red: 0.043, green: 0.043, blue: 0.047))
                Text("Score")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .contentShape(Rectangle())
        }
        .popover(isPresented: $presenting) {
            // Which scoreboard, who to follow and where it sits: one place for all of it.
            NavigationStack {
                PoolScoreboardSettingsView(model: model)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") {
                                presenting = false
                            }
                        }
                    }
            }
            .frame(minWidth: 380, idealWidth: 420, minHeight: 480, idealHeight: 640)
            .presentationDetents([.medium, .large])
        }
        // a link arrived from the share sheet: open the Score screen on it
        .onChange(of: sharedLink.link) { link in
            if link != nil {
                presenting = true
            }
        }
        .onAppear {
            sharedLink.takeSaved()
            if sharedLink.link != nil {
                presenting = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            sharedLink.takeSaved()
        }
    }
}

struct PoolScoreboardSettingsView: View {
    let model: Model
    @AppStorage("poolScoreboardSource") private var source: PoolScoreboardSource = .none
    @AppStorage("poolScoreboardTable") private var table: Int = 1
    @AppStorage("poolScoreboardBracketSlug") private var bracketSlug: String = ""
    @AppStorage("poolScoreboardBracketFollow") private var bracketFollow: String = ""
    @AppStorage("poolScoreboardPortraitAt") private var portraitAt: String = "top"
    @AppStorage("poolScoreboardPortraitSide") private var portraitSide: String = "left"
    @AppStorage("poolScoreboardPortraitSize") private var portraitSize: String = "m"
    @AppStorage("poolScoreboardDpEvent") private var digitalPoolEvent: String = ""
    @AppStorage("poolScoreboardDpFollow") private var digitalPoolFollow: String = ""
    @AppStorage("poolScoreboardCsEvent") private var cueScoreEvent: String = ""
    @AppStorage("poolScoreboardCsFollow") private var cueScoreFollow: String = ""
    @AppStorage("poolScoreboardTrinityTable") private var trinityTable: String = ""
    @AppStorage("poolScoreboardRackEmCode") private var rackEmCode: String = ""
    @AppStorage("poolScoreboardLink") private var link: String = ""
    @State private var onStreamUrl: String = ""
    @State private var shared: String = ""
    @State private var sharedMessage: String = ""
    @State private var sharedLooking = false

    // One box for whatever link the player was given. It works out whose event it
    // is (our bracket, DigitalPool, Rack Em App) and sets the rest of the screen up.
    private func takeSharedLink() {
        guard let link = PoolSharedLink.shared.link else {
            return
        }
        PoolSharedLink.shared.link = nil
        shared = link
        readShared()
    }

    private func readShared() {
        let text = shared.trim()
        shared = ""
        sharedMessage = ""
        guard !text.isEmpty else {
            return
        }
        let url = URL(string: text.contains("://") ? text : "https://\(text)")
        let host = (url?.host ?? "").lowercased()
        let parts = (url?.path ?? "").split(separator: "/").map(String.init)
        if host == URL(string: poolBracketBaseUrl)?.host, let slug = parts.first, isValidPoolBracketSlug(slug) {
            source = .bcBracket
            if bracketSlug != slug {
                bracketSlug = slug
                bracketFollow = ""
            }
            loadBracketEvents()
            loadBracketDetails()
            sharedMessage = String(localized: "A Billiards Collective bracket. Pick your team below.")
            return
        }
        if host.hasSuffix("rackemapp.com"), parts.count >= 3, parts[0] == "stream" {
            source = .rackEm
            rackEmCode = parts[parts.count - 1]
            sharedMessage = String(localized: "A Rack Em App table.")
            return
        }
        sharedLooking = true
        Task { @MainActor in
            let result = await poolFollowResolveLink(text)
            sharedLooking = false
            switch result {
            case let .found(event, follow):
                if event.hasPrefix("cuescore:") {
                    source = .cueScore
                    cueScoreFollow = follow
                    cueScoreEvent = event
                } else {
                    source = .digitalPool
                    digitalPoolFollow = follow
                    digitalPoolEvent = event
                }
                sharedMessage = follow.isEmpty
                    ? String(localized: "Found the tournament. Pick yourself below.")
                    : String(localized: "Found the match. Pick yourself below, or keep the match.")
            case .notAvailable:
                sharedMessage = String(localized: "That tournament can't be followed yet. Only tournaments set up for it can.")
            case let .notRecognised(message):
                sharedMessage = message ?? String(localized: "That link isn't one this app knows.")
            case .failed:
                sharedMessage = String(localized: "Couldn't check that link. Check the internet connection.")
            }
        }
    }
    @State private var bracketEvents: [PoolBracketEvent] = []
    @State private var bracketEventsState: PoolBracketEventsState = .loading

    @State private var bracketDetails: PoolBracketDetails?

    private func loadBracketDetails() {
        bracketDetails = nil
        let slug = bracketSlug
        guard !slug.isEmpty else {
            return
        }
        Task { @MainActor in
            let details = await loadPoolBracketDetails(slug: slug)
            if slug == bracketSlug {
                bracketDetails = details
            }
        }
    }

    private func followRow(title: String, value: String) -> some View {
        Button {
            bracketFollow = value
        } label: {
            HStack {
                Text(title)
                    .foregroundStyle(.primary)
                Spacer()
                if bracketFollow == value {
                    Image(systemName: "checkmark")
                }
            }
        }
    }

    private func loadBracketEvents() {
        bracketEventsState = .loading
        Task { @MainActor in
            if let events = await loadPoolBracketEvents() {
                bracketEvents = events
                bracketEventsState = .loaded
            } else {
                bracketEventsState = .failed
            }
        }
    }

    private func url() -> String? {
        makePoolScoreboardUrl(source: source,
                              table: table,
                              bracketSlug: bracketSlug,
                              bracketFollow: bracketFollow,
                              portraitPlace: "at=\(portraitAt)&side=\(portraitSide)&size=\(portraitSize)",
                              digitalPoolEvent: source == .cueScore ? cueScoreEvent : digitalPoolEvent,
                              digitalPoolFollow: source == .cueScore ? cueScoreFollow : digitalPoolFollow,
                              trinityTable: trinityTable,
                              rackEmCode: rackEmCode,
                              link: link)
    }

    var body: some View {
        Form {
            Section {
                TextField("Paste the event's link", text: $shared)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Button {
                    readShared()
                } label: {
                    if sharedLooking {
                        ProgressView()
                    } else {
                        Text("Find it")
                    }
                }
                .disabled(shared.trim().isEmpty || sharedLooking)
            } header: {
                Text("Were you sent a link?")
            } footer: {
                if sharedMessage.isEmpty {
                    Text("A tournament, bracket or match link. The app works out the rest. A scoring link is used once and not kept.")
                } else {
                    Text(sharedMessage)
                }
            }
            Section {
                Picker("Scoreboard", selection: $source) {
                    ForEach(PoolScoreboardSource.allCases, id: \.self) {
                        Text($0.rawValue)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Or pick the scorekeeper")
            }
            switch source {
            case .none:
                EmptyView()
            case .bcBracket:
                Section {
                    switch bracketEventsState {
                    case .loading:
                        HCenter {
                            ProgressView()
                        }
                    case .failed:
                        Text("Couldn't get the events. Check the internet connection.")
                        Button("Try again") {
                            loadBracketEvents()
                        }
                    case .loaded:
                        if bracketEvents.isEmpty {
                            Text("No events are on right now.")
                        }
                        ForEach(bracketEvents) { event in
                            Button {
                                if bracketSlug != event.slug {
                                    bracketSlug = event.slug
                                    bracketFollow = ""
                                    loadBracketDetails()
                                }
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(event.name)
                                            .foregroundStyle(.primary)
                                        if !event.details().isEmpty {
                                            Text(event.details())
                                                .font(.footnote)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer()
                                    if event.slug == bracketSlug {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    }
                } header: {
                    Text("Which event")
                }
                .onAppear {
                    loadBracketEvents()
                    loadBracketDetails()
                }
                if let bracketDetails, !bracketSlug.isEmpty {
                    Section {
                        ForEach(bracketDetails.teams) { team in
                            followRow(title: team.name, value: "team:\(team.id)")
                        }
                    } header: {
                        Text("Follow a team")
                    } footer: {
                        Text("The scoreboard stays with this team all event, whichever table they play on.")
                    }
                    Section {
                        followRow(title: String("The event's stream tables"), value: "")
                        ForEach(bracketDetails.tables) { table in
                            followRow(title: String("Table \(table.label)"), value: "tables:\(table.label)")
                        }
                    } header: {
                        Text("Or follow a table")
                    } footer: {
                        Text("For a camera that stays on one table. The scoreboard shows whichever match is played there.")
                    }
                }
            case .digitalPool:
                PoolFollowSections(scorekeeper: "digitalpool",
                                   eventKey: "poolScoreboardDpEvent",
                                   followKey: "poolScoreboardDpFollow")
            case .cueScore:
                PoolFollowSections(scorekeeper: "cuescore",
                                   eventKey: "poolScoreboardCsEvent",
                                   followKey: "poolScoreboardCsFollow")
            case .centex, .upl:
                Section {
                    Picker("Table", selection: $table) {
                        Text("Main table").tag(1)
                        Text("Second table").tag(2)
                        Text("Third table").tag(3)
                        Text("Fourth table").tag(4)
                    }
                } footer: {
                    Text("The match on this table is picked on the stream deck, not here.")
                }
            case .trinity:
                Section {
                    TextField("Table number", text: $trinityTable)
                        .keyboardType(.numberPad)
                } footer: {
                    Text("The number of the table you are streaming.")
                }
            case .rackEm:
                Section {
                    TextField("Table code, like T-H4N5", text: $rackEmCode)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                } footer: {
                    Text("The code is on the table's Push Match screen. It changes with the table.")
                }
            case .link:
                Section {
                    TextField("Paste the scoreboard link", text: $link)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } footer: {
                    Text("The scoreboard link for your match or table.")
                }
            }
            Section {
                Button {
                    if let url = url() {
                        model.setPoolScoreboard(url: url)
                        onStreamUrl = model.poolScoreboardUrl()
                    }
                } label: {
                    HCenter {
                        Text(source == .none ? "Take the scoreboard off" : "Put it on the stream")
                    }
                }
                .disabled(url() == nil || url() == onStreamUrl)
            } footer: {
                if onStreamUrl.isEmpty {
                    Text("No scoreboard is on the stream.")
                } else {
                    Text("On the stream now: \(onStreamUrl)")
                }
            }
            // Only a portrait stream has room to move the scoreboard; a wide one keeps
            // its bar along the bottom.
            if model.stream.portrait, [.bcBracket, .digitalPool, .cueScore].contains(source) {
                Section {
                    PoolScoreboardPlacementView(model: model)
                } footer: {
                    Text("It moves as you choose.")
                }
            }
        }
        .navigationTitle("Scoreboard")
        .onAppear {
            onStreamUrl = model.poolScoreboardUrl()
            takeSharedLink()
        }
        .onReceive(PoolSharedLink.shared.$link) { link in
            if link != nil {
                takeSharedLink()
            }
        }
    }
}
