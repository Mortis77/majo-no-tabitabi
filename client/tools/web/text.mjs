// Before the game boots we need just the browser messages from G.t's locale data.
const messages = typeof document === 'undefined' ? {} : JSON.parse(document.getElementById('words').textContent);
export function t(key, n = '') {
    return (messages[key] || key).replace('{n}', () => String(n));
}
