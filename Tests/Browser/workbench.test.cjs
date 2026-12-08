'use strict';

const assert = require('node:assert/strict');
const { once } = require('node:events');
const { readFile } = require('node:fs/promises');
const { createServer } = require('node:http');
const { resolve } = require('node:path');
const { test, before, after } = require('node:test');
const { chromium, webkit } = require('playwright');

const engines = { chromium, webkit };
const engine = process.env.VEYKRETH_BROWSER || 'chromium';
assert.ok(engines[engine], 'VEYKRETH_BROWSER must be chromium or webkit');
let browser, server, url;

before(async () => {
  const file = await readFile(resolve(__dirname, '../../docs/index.html'));
  server = createServer((req, res) => {
    if (req.method !== 'GET' || req.url !== '/') {
      res.writeHead(404).end();
      return;
    }
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(file);
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  url = 'http://127.0.0.1:' + server.address().port;
  const executablePath = engine === 'chromium' ? process.env.VEYKRETH_CHROMIUM_EXECUTABLE : undefined;
  browser = await engines[engine].launch(executablePath ? { executablePath } : {});
});

after(async () => {
  try {
    if (browser) await browser.close();
  } finally {
    if (server?.listening) await new Promise(resolve => server.close(resolve));
  }
});

async function visit(t, beforeLoad) {
  const context = await browser.newContext({
    viewport: { width: 390, height: 844 },
    deviceScaleFactor: 3, isMobile: true, hasTouch: true,
    locale: 'en-US', acceptDownloads: true,
  });
  const errors = [];
  t.after(async () => {
    await context.close();
    assert.deepEqual(errors, [], 'Unexpected browser errors');
  });
  const page = await context.newPage();
  page.on('pageerror', error => errors.push(error.message));
  if (beforeLoad) await beforeLoad(page);
  await page.goto(url);
  return page;
}

async function visibleState(page) {
  return page.locator('#values .value').evaluateAll(rows => Object.fromEntries(rows.map(row => {
    const label = row.querySelector('span').textContent;
    const n = Number(row.querySelector('strong').textContent.replaceAll(',', ''));
    return [label.replace(/ \(frozen\)$/, '').toLowerCase(), { n, frozen: label.endsWith(' (frozen)') }];
  })));
}

async function edit(page, field, value) {
  await page.locator('#field').selectOption(field);
  await page.locator('#number').fill(String(value));
  await page.locator('#apply').tap();
}

async function audit(page) {
  const [download] = await Promise.all([
    page.waitForEvent('download'),
    page.locator('#export').tap(),
  ]);
  assert.equal(download.suggestedFilename(), 'veykreth-audit.json');
  const stream = await download.createReadStream();
  const chunks = [];
  for await (const chunk of stream) chunks.push(chunk);
  const result = JSON.parse(Buffer.concat(chunks));
  assert.equal(result.scope, 'owned-simulation');
  assert.ok(Array.isArray(result.audit));
  return result;
}

const timebox = { timeout: 40_000 };

test('touch controls edit, freeze and undo without rewinding distance; export matches the screen', timebox, async t => {
  const page = await visit(t);
  assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth),
    'The workbench should fit the mobile viewport without horizontal scrolling');
  await page.locator('#drive').tap();
  await edit(page, 'energy', 80);
  await page.locator('#freeze').tap();
  await page.locator('#drive').tap();
  const frozen = await visibleState(page);
  assert.deepEqual(frozen.energy, { n: 80, frozen: true });
  assert.equal(frozen.distance.n, 40);

  await page.locator('#undo').tap();
  await page.locator('#undo').tap();
  const restored = await visibleState(page);
  assert.deepEqual(restored.energy, { n: 90, frozen: false });
  assert.equal(restored.distance.n, 40);
  const report = await audit(page);
  assert.deepEqual(report.state, { energy: 90, speed: 20, distance: 40 });
  assert.deepEqual(report.locked, { energy: false, speed: false, distance: false });
  assert.deepEqual(report.audit.map(e => e.revision), [1, 2, 3, 4, 5, 6]);
  assert.deepEqual(report.audit.map(e => e.label),
    ['Drive', 'Edit energy', 'Toggle freeze energy', 'Drive', 'Undo energy', 'Undo energy']);
  for (let n = 1; n < report.audit.length; n++) {
    assert.deepEqual(report.audit[n].before, report.audit[n - 1].after);
  }
  assert.deepEqual(report.audit.at(-1).after, { state: report.state, locked: report.locked });
});

test('reload restores values and locks, but not session-only audit or undo', timebox, async t => {
  const page = await visit(t);
  await edit(page, 'speed', 50);
  await page.locator('#freeze').tap();
  await page.locator('#drive').tap();
  await page.reload();
  const values = await visibleState(page);
  assert.deepEqual(values.speed, { n: 50, frozen: true });
  assert.equal(values.energy.n, 90);
  assert.equal(values.distance.n, 50);
  assert.match(await page.locator('#status').textContent(), /Previous session recovered/);
  assert.equal(await page.locator('#undo').isDisabled(), true);
  assert.deepEqual((await audit(page)).audit, []);
  await page.locator('#drive').tap();
  const next = await audit(page);
  assert.equal(next.audit.length, 1);
  assert.equal(next.audit[0].revision, 4, 'New actions continue the saved revision');
});

test('bad inputs and self-test do not change the workbench; reset survives reload', timebox, async t => {
  const page = await visit(t);
  await edit(page, 'energy', 101);
  assert.match(await page.locator('#status').textContent(), /outside allowed range/);
  await edit(page, 'energy', '12.5');
  assert.match(await page.locator('#status').textContent(), /whole number/);
  assert.deepEqual((await audit(page)).audit, []);
  await page.locator('#drive').tap();
  const before = await visibleState(page);
  await page.locator('#selftest').tap();
  const text = await page.locator('#testreport').textContent();
  const result = /^(\d+)\/(\d+) self-tests passed$/.exec(text);
  assert.ok(result && Number(result[2]) > 0 && result[1] === result[2], text);
  assert.deepEqual(await visibleState(page), before);
  assert.equal((await audit(page)).audit.length, 1);

  await page.locator('#reset').tap();
  await page.reload();
  assert.deepEqual((await audit(page)).state, { energy: 100, speed: 20, distance: 0 });
  assert.equal(await page.locator('#undo').isDisabled(), true);
});

test('unavailable browser storage leaves a usable temporary session', timebox, async t => {
  const page = await visit(t, page => page.addInitScript(() => {
    Object.defineProperty(window, 'localStorage', {
      get() { throw new DOMException('Storage unavailable', 'SecurityError'); },
    });
  }));
  assert.match(await page.locator('#sessionstatus').textContent(), /session is temporary/);
  await page.locator('#drive').tap();
  assert.equal((await visibleState(page)).distance.n, 20);
  await page.reload();
  assert.equal((await visibleState(page)).distance.n, 0);
});
