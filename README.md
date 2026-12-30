# Expense Chat for iOS

A small SwiftUI expense tracker with a chat that answers from the expenses on the phone. The chat is [AI Connect](https://github.com/tensorpass/aiconnect), so each answer runs on the person's own AI account and the app holds no API key.

You can ask "How much did I spend on food this month?" or say "Add lunch for 250 today". The model reads and changes expenses only through four tools written in Swift.

## How it works

```
SwiftUI app                                   Chat page (docs/)
ExpenseStore, saved on the device             <aiconnect-chat>
        |                                            |
ExpenseTools  <- ChatBridge <- postMessage <- bridge.js (ToolSource)
        |
        +-- a read answers at once
        +-- a change waits for a native alert
```

- `ExpenseCore` is a Swift package with the expense rules and the tools. It has no UI, so its tests run without a simulator.
- `ExpenseChat` is the app. `ChatBridge` implements `WKScriptMessageHandlerWithReply`, so a tool call from the page is a promise that Swift resolves or rejects.
- `docs` is the chat page, hosted on GitHub Pages. `bridge.js` implements AI Connect's `ToolSource`.

## Decisions

- **The app confirms changes, not the page.** AI Connect has an approval card, but it runs in the page, and its README says that a check made in the page alone could be skipped by a script there. The alert here is native, and nothing is saved before the person taps Add or Delete.
- **The bridge checks who is asking.** The OpenRouter sign in loads in the same web view and sees the same message handler. `ChatBridge` answers only the main frame of the chat page's own origin.
- **The app sends the list of tools.** The page is hosted and the app is installed, so their versions can differ. The page never offers a tool the app does not have.
- **Popups return nil.** AI Connect then signs in through the page itself and comes back to the chat. Links with `target="_blank"` open in Safari.
- **Days are stored without a time**, so an expense does not move to another date when the time zone changes.

## Run it

You need Xcode 16 or later and iOS 17 or later.

1. Open `ExpenseChat.xcodeproj` and run the `ExpenseChat` scheme.
2. In the Ask tab, choose OpenRouter and sign in.

To work on the chat page, serve it with `python3 -m http.server 4710 -d docs` and set `CHAT_PAGE_URL` to `http://localhost:4710/` in the scheme's environment variables.

## Tests

```bash
swift test --package-path ExpenseCore
node --test web-tests/*.mjs
```

## Limits

- What the tools return goes to the AI provider the person connected. The expenses file itself stays on the device.
- The expense tools work with accounts that sign in on the page, such as OpenRouter. ChatGPT and Claude open the page in the TensorPass app's own browser, which cannot reach this app's data, and the page says so there.
- The page has no TensorPass site key, so there are no free answers before signing in.
