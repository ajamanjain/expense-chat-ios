// AI Connect's ToolSource on top of the iOS app's message handler. The handler answers with a promise
// (WKScriptMessageHandlerWithReply), so a tool that throws in Swift rejects here and the model reads why.
export function nativeTools(handler) {
  return {
    async listTools() {
      return JSON.parse(await handler.postMessage({ type: 'list' }));
    },

    async callTool(name, args, { signal, callId = crypto.randomUUID() } = {}) {
      signal?.throwIfAborted();
      // Stop in the chat also closes the confirmation the app may be showing.
      const cancel = () => { handler.postMessage({ type: 'cancel', callId }).catch(() => {}); };
      signal?.addEventListener('abort', cancel, { once: true });
      try {
        return await handler.postMessage({ type: 'call', callId, name, arguments: JSON.stringify(args ?? {}) });
      } finally {
        signal?.removeEventListener('abort', cancel);
      }
    },
  };
}

export function systemPrompt(now = new Date()) {
  const pad = (number) => String(number).padStart(2, '0');
  const today = `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())}`;
  return [
    'You help a person with the expenses kept in this iPhone app.',
    `Today is ${today}.`,
    'Read the expenses with the tools before you answer, and never guess an amount.',
    'Use spending_summary for totals. Name the currency the tool returns.',
    'The app asks the person to confirm each change, so do not ask for a confirmation yourself.',
  ].join(' ');
}
