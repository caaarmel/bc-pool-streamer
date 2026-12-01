import SwiftUI

// Pool Streamer: one plain screen for putting a scoreboard on the stream.
// It keeps a single Browser widget and adds it to every scene, so the
// streamer never has to open Scenes or Widgets.

private let poolScoreboardWidgetName = "Pool Streamer scoreboard"

enum PoolScoreboardSource: String, CaseIterable {
    case none = "No scoreboard"
    case centex = "CenTex Pool Tour"
    case upl = "UPL San Antonio"
    case trinity = "Quick Courier (Trinity)"
    case rackEm = "Rack Em App table"
    case link = "Billiards Collective bracket or any link"
}

func makePoolScoreboardUrl(source: PoolScoreboardSource,
                           table: Int,
                           trinityTable: String,
                           rackEmCode: String,
                           link: String) -> String?
{
    switch source {
    case .none:
        return ""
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
                widget.browser.width = 1920
                widget.browser.height = 1080
                widget.browser.baseFps = 10
                database.widgets.append(widget)
            }
            widget.browser.url = url
            widget.enabled = true
            for scene in database.scenes where !scene.widgets.contains(where: { $0.widgetId == widget.id }) {
                scene.widgets.append(SettingsSceneWidget(widget: widget))
            }
        }
        resetSelectedScene(changeScene: false, attachCamera: false)
    }
}

struct PoolScoreboardSettingsView: View {
    let model: Model
    @AppStorage("poolScoreboardSource") private var source: PoolScoreboardSource = .none
    @AppStorage("poolScoreboardTable") private var table: Int = 1
    @AppStorage("poolScoreboardTrinityTable") private var trinityTable: String = ""
    @AppStorage("poolScoreboardRackEmCode") private var rackEmCode: String = ""
    @AppStorage("poolScoreboardLink") private var link: String = ""
    @State private var onStreamUrl: String = ""

    private func url() -> String? {
        makePoolScoreboardUrl(source: source,
                              table: table,
                              trinityTable: trinityTable,
                              rackEmCode: rackEmCode,
                              link: link)
    }

    var body: some View {
        Form {
            Section {
                Picker("Scoreboard", selection: $source) {
                    ForEach(PoolScoreboardSource.allCases, id: \.self) {
                        Text($0.rawValue)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } header: {
                Text("Which scoreboard")
            }
            switch source {
            case .none:
                EmptyView()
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
        }
        .navigationTitle("Scoreboard")
        .onAppear {
            onStreamUrl = model.poolScoreboardUrl()
        }
    }
}
