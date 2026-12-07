import assert from 'node:assert/strict';
import fs from 'node:fs';
import test from 'node:test';
import vm from 'node:vm';

const index = fs.readFileSync('web/index.html', 'utf8');
const shellScript = [...index.matchAll(/<script>([\s\S]*?)<\/script>/g)]
  .map((match) => match[1])
  .find((source) => source.includes('funapp-shell'));

// Runs the inline loading-shell script against a minimal stub DOM.
function runShell(languages) {
  const listeners = [];
  const timers = new Map();
  const frames = [];
  const problem = { hidden: true, lang: '' };
  const text = { textContent: '' };
  const reload = { textContent: '', clicks: [] };
  reload.addEventListener = (_, handler) => reload.clicks.push(handler);
  const shell = {
    removed: false,
    attributes: { 'aria-busy': 'true' },
    querySelector: () => problem,
    setAttribute(name, value) { this.attributes[name] = value; },
    remove() { this.removed = true; },
  };
  const elements = { 'funapp-shell': shell, 'funapp-problem-text': text, 'funapp-reload': reload };
  const reloads = { count: 0 };
  let nextTimer = 0;
  const window = {
    addEventListener: (type, handler, options) =>
      listeners.push({ type, handler, capture: options === true, once: options?.once === true }),
    removeEventListener: (type, handler, capture) => {
      const at = listeners.findIndex((l) => l.type === type && l.handler === handler && l.capture === (capture === true));
      if (at >= 0) listeners.splice(at, 1);
    },
  };
  const navigator = languages === undefined ? { language: 'en-US' } : { languages, language: languages[0] };
  vm.runInNewContext(shellScript, {
    window, navigator,
    document: { getElementById: (id) => elements[id] },
    location: { reload() { reloads.count++; } },
    setTimeout: (fn) => { timers.set(++nextTimer, fn); return nextTimer; },
    clearTimeout: (id) => timers.delete(id),
    requestAnimationFrame: (fn) => frames.push(fn),
  });
  const fire = (type, event = {}) => listeners.filter((l) => l.type === type).forEach((l) => {
    if (l.once) listeners.splice(listeners.indexOf(l), 1);
    l.handler(event);
  });
  return { problem, text, reload, shell, listeners, timers, frames, reloads, fire };
}

test('the shell script is present', () => {
  assert.ok(shellScript);
});

test('language codes match the application catalogs', () => {
  const catalogs = fs.readdirSync('lib/l10n')
    .map((name) => /^app_(\w+)\.arb$/.exec(name)?.[1])
    .filter(Boolean)
    .sort();
  const codes = [...shellScript.matchAll(/^\s{8}(\w\w): \[/gm)].map((m) => m[1]).sort();
  assert.deepEqual(codes, catalogs);
});

for (const [preferred, expected] of [
  [['es-MX'], 'es'],
  [['cy'], 'cy'],
  [['be-BY'], 'be'],
  [['EN-gb'], 'en'],
  [['fr-FR', 'es-ES', 'cy'], 'es'],
  [['fr', 'de'], 'en'],
  [['constructor'], 'en'],
  [[], 'en'],
  [undefined, 'en'],
]) {
  test(`selects ${expected} for ${JSON.stringify(preferred)}`, () => {
    const { problem, text, reload } = runShell(preferred);
    assert.equal(problem.lang, expected);
    assert.ok(text.textContent.length > 20);
    assert.ok(reload.textContent.length > 0);
    assert.ok(text.textContent.length < 160, 'keep the message short');
  });
}

test('each language has distinct text', () => {
  const texts = ['en', 'es', 'cy', 'be'].map((lang) => runShell([lang]).text.textContent);
  assert.equal(new Set(texts).size, 4);
});

test('failure UI stays hidden until a script fails, an unhandled rejection occurs or startup is slow', () => {
  const unrelated = runShell(['en']);
  unrelated.fire('error', { target: { tagName: 'IMG' } });
  assert.equal(unrelated.problem.hidden, true);

  const scriptFailure = runShell(['en']);
  scriptFailure.fire('error', { target: { tagName: 'SCRIPT' } });
  assert.equal(scriptFailure.problem.hidden, false);

  const rejected = runShell(['en']);
  rejected.fire('unhandledrejection');
  assert.equal(rejected.problem.hidden, false);

  const slow = runShell(['en']);
  [...slow.timers.values()].forEach((fn) => fn());
  assert.equal(slow.problem.hidden, false);
});

test('after the first frame the shell is removed and failure handling is torn down', () => {
  const shell = runShell(['en']);
  shell.fire('flutter-first-frame');
  shell.frames.forEach((fn) => fn());

  assert.equal(shell.shell.removed, true);
  assert.equal(shell.timers.size, 0, 'slow-start timer cleared');
  assert.deepEqual(shell.listeners.map((l) => l.type), [], 'no listeners remain');

  shell.fire('error', { target: { tagName: 'SCRIPT' } });
  shell.fire('unhandledrejection');
  assert.equal(shell.problem.hidden, true, 'late errors cannot reactivate the failure UI');
});

test('the shell is busy during normal startup and the markup starts busy', () => {
  assert.match(index, /<div id="funapp-shell" aria-busy="true">/);
  const shell = runShell(['en']);
  assert.equal(shell.shell.attributes['aria-busy'], 'true');
  assert.equal(shell.problem.hidden, true);
});

for (const [name, trigger] of [
  ['a script load failure', (s) => s.fire('error', { target: { tagName: 'SCRIPT' } })],
  ['an unhandled rejection', (s) => s.fire('unhandledrejection')],
  ['a slow start', (s) => [...s.timers.values()].forEach((fn) => fn())],
]) {
  test(`${name} clears busy so the alert is announced, and Reload works`, () => {
    const shell = runShell(['en']);
    trigger(shell);

    assert.equal(shell.shell.attributes['aria-busy'], 'false');
    assert.equal(shell.problem.hidden, false);
    assert.equal(shell.shell.removed, false, 'the shell stays until Flutter takes over');
    shell.reload.clicks[0]();
    assert.equal(shell.reloads.count, 1);
  });
}

test('an unrelated error leaves the shell busy', () => {
  const shell = runShell(['en']);
  shell.fire('error', { target: { tagName: 'IMG' } });
  assert.equal(shell.shell.attributes['aria-busy'], 'true');
});

test('the failure alert is not nested in a busy region once shown', () => {
  assert.match(index, /role="alert" hidden/);
  const show = /function showProblem\(\) \{([^}]*)\}/.exec(shellScript)[1];
  assert.ok(show.indexOf("'aria-busy', 'false'") < show.indexOf('problem.hidden = false'),
    'busy is cleared before the alert is revealed');
});
