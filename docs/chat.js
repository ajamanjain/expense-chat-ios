import { nativeTools, systemPrompt } from './bridge.js';

const handler = window.webkit?.messageHandlers?.expenses;

if (handler) {
  const chat = document.createElement('aiconnect-chat');
  const attributes = {
    variant: 'inline',
    heading: 'Expense assistant',
    intro: 'Ask about your spending, or add an expense in your own words.',
    placeholder: 'Ask about your expenses',
    system: systemPrompt(),
    suggestions: JSON.stringify(['How much did I spend this month?', 'Add lunch for 250 today']),
    'tool-labels': JSON.stringify({
      list_expenses: 'Reading your expenses',
      spending_summary: 'Adding up your spending',
      add_expense: 'Adding an expense',
      delete_expense: 'Deleting an expense',
    }),
    credit: '',
  };
  for (const [name, value] of Object.entries(attributes)) {
    chat.setAttribute(name, value);
  }
  chat.tools = nativeTools(handler);
  document.body.append(chat);
} else {
  document.querySelector('#outside').hidden = false;
}
