// Runs the exact JavaScript the app injects into a page against a real DOM
// (jsdom), so the page map, the typing and the submit are checked without a
// phone. The scripts are read out of lib/data/web_agent.dart, so there is only
// one copy of them.
import { readFileSync } from 'node:fs';
import { JSDOM } from 'jsdom';

const src = readFileSync(new URL('../lib/data/web_agent.dart', import.meta.url), 'utf8');

function script(name) {
  const re = new RegExp(`${name} = r'''([\\s\\S]*?)'''`);
  const m = src.match(re);
  if (!m) throw new Error(`missing script ${name}`);
  return m[1];
}

const mapScript = script('_mapScript');
const clickFn = script('clickFn');
const typeFn = script('typeFn');
const submitFn = script('submitFn');

const html = `<!doctype html><html><head><title>Create an account</title></head>
<body>
  <h1>Create an account</h1>
  <p>Sign up to get your API key.</p>
  <form id="f" action="/done">
    <label for="email">Email</label>
    <input id="email" name="email" type="email" placeholder="you@example.com">
    <label for="pw">Password</label>
    <input id="pw" name="passwd" type="password">
    <button id="go" type="submit">Create account</button>
  </form>
  <a id="terms" href="/terms">Terms of service</a>
  <button id="toggle" type="button">Show more</button>
</body></html>`;

const dom = new JSDOM(html, { url: 'https://example.test/signup', runScripts: 'outside-only' });
const { window } = dom;
const { document } = window;

// jsdom does no layout, so every box is zero by default; the map skips those.
window.HTMLElement.prototype.getBoundingClientRect = function () {
  return { width: 120, height: 24, top: 0, left: 0, right: 120, bottom: 24, x: 0, y: 0 };
};

let submitted = false;
let clickedToggle = false;
document.getElementById('f').addEventListener('submit', (e) => {
  e.preventDefault();
  submitted = true;
});
document.getElementById('toggle').addEventListener('click', () => {
  clickedToggle = true;
});

const run = (code) => window.eval(code);

// 1. the page map
const raw = run(mapScript);
const map = JSON.parse(raw);
if (map.ti !== 'Create an account') throw new Error(`title: ${map.ti}`);
if (!map.t.includes('Sign up to get your API key')) throw new Error('page text missing');
const kinds = map.els.map((e) => e.k);
const labels = map.els.map((e) => e.l);
if (!kinds.includes('email')) throw new Error(`no email field in ${JSON.stringify(map.els)}`);
if (!kinds.includes('password')) throw new Error('no password field');
if (!labels.includes('Create account')) throw new Error('no submit button label');
const emailIdx = map.els.findIndex((e) => e.k === 'email') + 1;
const pwIdx = map.els.findIndex((e) => e.k === 'password') + 1;
const submitIdx = map.els.findIndex((e) => e.l === 'Create account') + 1;
const toggleIdx = map.els.findIndex((e) => e.l === 'Show more') + 1;
const linkIdx = map.els.findIndex((e) => e.k === 'link') + 1;

// 2. typing lands in the field and fires the events frameworks listen for
let inputEvents = 0;
document.getElementById('email').addEventListener('input', () => inputEvents++);
if (run(`(function(){return (${typeFn})(${emailIdx}, 'mostafa@example.com');})()`) !== 'typed') {
  throw new Error('email did not type');
}
if (document.getElementById('email').value !== 'mostafa@example.com') {
  throw new Error('email value not set');
}
if (inputEvents < 1) throw new Error('no input event fired');
if (run(`(function(){return (${typeFn})(${pwIdx}, 'Sup3rSecretPass');})()`) !== 'typed') {
  throw new Error('password did not type');
}
if (document.getElementById('pw').value !== 'Sup3rSecretPass') throw new Error('password not set');

// 3. a button clicks, a link is recognised
if (run(`(function(){return (${clickFn})(${toggleIdx});})()`) !== 'clicked') throw new Error('click failed');
if (!clickedToggle) throw new Error('click handler did not run');
if (!linkIdx) throw new Error('link not mapped');

// 4. submitting the form actually submits it
if (run(`(function(){return (${submitFn})(${submitIdx});})()`) !== 'submitted') throw new Error('submit failed');
if (!submitted) throw new Error('form did not submit');

// 5. a field that is not a field is refused instead of silently doing nothing
if (run(`(function(){return (${typeFn})(${toggleIdx}, 'x');})()`) !== 'not-a-field') {
  throw new Error('typing into a button was not refused');
}

// 6. a card field is visible in the map, which is what stops the run
const dom2 = new JSDOM(`<!doctype html><html><body>
  <input id="cc" name="cc-number" autocomplete="cc-number" placeholder="Card number">
</body></html>`, { url: 'https://shop.test/pay', runScripts: 'outside-only' });
dom2.window.HTMLElement.prototype.getBoundingClientRect = () => ({ width: 120, height: 24, top: 0, left: 0, right: 120, bottom: 24, x: 0, y: 0 });
const payMap = JSON.parse(dom2.window.eval(mapScript));
if (!payMap.els.some((e) => e.n.includes('cc-number'))) throw new Error('card field not mapped');

console.log('dom check ok:', {
  elements: map.els.length,
  kinds,
  submitted,
  clickedToggle,
});
