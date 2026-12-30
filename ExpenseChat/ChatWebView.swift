import SwiftUI
import WebKit

/// The hosted chat page, with the expense tools attached.
struct ChatWebView: UIViewRepresentable {
    let page: URL
    let store: ExpenseStore
    let confirmer: ChangeConfirmer
    /// Changing this number loads the chat again.
    let reloads: Int
    @Binding var loadError: String?

    func makeCoordinator() -> Coordinator {
        Coordinator(loadError: $loadError)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addScriptMessageHandler(
            ChatBridge(store: store, confirmer: confirmer, page: page),
            contentWorld: .page, name: ChatBridge.handlerName)
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        context.coordinator.reloads = reloads
        webView.load(URLRequest(url: page))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.reloads != reloads else { return }
        context.coordinator.reloads = reloads
        webView.load(URLRequest(url: page))
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var reloads = 0
        private let loadError: Binding<String?>

        init(loadError: Binding<String?>) {
            self.loadError = loadError
        }

        func webView(_ webView: WKWebView,
                     decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
            guard let url = action.request.url, action.targetFrame?.isMainFrame == true else { return .allow }
            // A web view cannot follow universal links or other apps' schemes, so iOS opens those.
            // Every other page, such as OpenRouter's sign in, stays here so it can come back to the chat.
            let isWebPage = ["https", "http", "about"].contains(url.scheme ?? "")
            guard isWebPage, url.host() != "tensorpass.app" else {
                await UIApplication.shared.open(url)
                return .cancel
            }
            return .allow
        }

        // Links with target="_blank", such as the sources in an answer, open in Safari.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = action.request.url, ["https", "http"].contains(url.scheme ?? "") {
                UIApplication.shared.open(url)
            }
            return nil
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            loadError.wrappedValue = nil
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: any Error) {
            report(error)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
            report(error)
        }

        private func report(_ error: any Error) {
            let failure = error as NSError
            // A navigation cancelled above, or replaced by the next one, is not a failure.
            let isCancelled = failure.code == NSURLErrorCancelled
                || (failure.domain == "WebKitErrorDomain" && failure.code == 102)
            if !isCancelled {
                loadError.wrappedValue = error.localizedDescription
            }
        }
    }
}
