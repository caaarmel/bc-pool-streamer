import UIKit
import UniformTypeIdentifiers

// Pool Streamer in the share sheet: takes the link someone shared (an event, a
// bracket, a match) and hands it to the app, which turns it into a scoreboard.
// The link is passed on once and kept nowhere by this extension, except on the
// clipboard when the app could not be opened.
final class ShareViewController: UIViewController {
    private let label = UILabel()
    private var started = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        label.numberOfLines = 0
        label.textAlignment = .center
        label.font = .preferredFont(forTextStyle: .body)
        label.text = "Sending to Pool Streamer…"
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !started else {
            return
        }
        started = true
        Task { @MainActor in
            guard let link = await sharedLink() else {
                finish(message: "That doesn't look like a link.")
                return
            }
            // Leave the link where the app will find it when it next comes to the front,
            // then try to bring the app forward.
            let saved = saveForApp(link)
            var components = URLComponents()
            components.scheme = "poolstreamer"
            components.host = "share"
            if !saved {
                components.queryItems = [URLQueryItem(name: "link", value: link)]
            }
            if let url = components.url, openApp(url) {
                extensionContext?.completeRequest(returningItems: nil)
            } else if saved {
                finish(message: "Saved. Open Pool Streamer to use it.")
            } else {
                UIPasteboard.general.string = link
                finish(message: "Copied. Open Pool Streamer, tap Score and paste it.")
            }
        }
    }

    private func saveForApp(_ link: String) -> Bool {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "PoolStreamerAppGroup") as? String,
              let defaults = UserDefaults(suiteName: group)
        else {
            return false
        }
        defaults.set(link, forKey: "sharedLink")
        defaults.set(Date().timeIntervalSince1970, forKey: "sharedLinkAt")
        return defaults.string(forKey: "sharedLink") == link
    }

    private func finish(message: String) {
        label.text = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            self?.extensionContext?.completeRequest(returningItems: nil)
        }
    }

    private func sharedLink() async -> String? {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        for item in items {
            for provider in item.attachments ?? [] {
                if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier),
                   let url = try? await provider.loadItem(forTypeIdentifier: UTType.url.identifier) as? URL
                {
                    return url.absoluteString
                }
                if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier),
                   let text = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier) as? String,
                   let link = firstLink(in: text)
                {
                    return link
                }
            }
        }
        return nil
    }

    // A shared message is often words with a link in it: take the link.
    private func firstLink(in text: String) -> String? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        return detector?.firstMatch(in: text, options: [], range: range)?.url?.absoluteString
    }

    // An extension has no direct way to open its own app, so ask the application
    // object further up the responder chain. For a public release this should
    // become a shared container the app reads when it opens.
    private func openApp(_ url: URL) -> Bool {
        let selector = NSSelectorFromString("openURL:options:completionHandler:")
        typealias Open = @convention(c) (AnyObject, Selector, NSURL, NSDictionary, AnyObject?) -> Void
        var responder: UIResponder? = self
        while let current = responder {
            if String(describing: type(of: current)).contains("Application"), current.responds(to: selector),
               let implementation = current.method(for: selector)
            {
                unsafeBitCast(implementation, to: Open.self)(current, selector, url as NSURL, NSDictionary(), nil)
                return true
            }
            responder = current.next
        }
        return false
    }
}
