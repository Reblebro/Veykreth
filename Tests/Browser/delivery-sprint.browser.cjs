'use strict';
const assert = require('node:assert/strict');
const { once } = require('node:events');
const { readFile } = require('node:fs/promises');
const { createServer } = require('node:http');
const { resolve } = require('node:path');
const { test } = require('node:test');
const { chromium, webkit } = require('playwright');

test('phone-sized lab applies a tuning edit and completes the actual sprint', { timeout: 30000 }, async t => {
    const file = await readFile(resolve(__dirname, '../../docs/index.html'));
    const server = createServer((req, res) => {
        if (req.url !== '/') return res.writeHead(404).end();
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(file);
    });
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    t.after(() => new Promise(resolve => server.close(resolve)));

    const engine = process.env.VEYKRETH_BROWSER || 'chromium';
    assert.ok(engine === 'chromium' || engine === 'webkit');
    const executablePath = engine === 'chromium' ? process.env.VEYKRETH_CHROMIUM_EXECUTABLE : undefined;
    const browser = await (engine === 'webkit' ? webkit : chromium).launch(
        executablePath ? { executablePath } : {});
    try {
        const page = await browser.newPage({
            viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, locale: 'en-US'
        });
        const errors = [];
        page.on('pageerror', e => errors.push(e.message));
        await page.goto('http://127.0.0.1:' + server.address().port);
        assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
        await page.getByRole('button', { name: 'Start sprint' }).tap();
        await page.locator('#drive').tap();
        assert.match(await page.locator('#sprint-status').textContent(), /^20 \/ 300 m/);
        await page.locator('#field').selectOption('speed');
        await page.locator('#number').fill('150');
        await page.locator('#apply').tap();
        await page.getByRole('button', { name: 'Restart sprint' }).tap();
        await page.locator('#drive').tap();
        assert.match(await page.locator('#sprint-status').textContent(), /^150 \/ 300 m/);
        await page.locator('#drive').tap();
        assert.equal(await page.locator('#sprint-status').textContent(), 'Delivered in 2 of 4 drives.');
        assert.equal(await page.locator('#sprint-progress').getAttribute('value'), '300');
        await page.reload();
        assert.equal(await page.locator('#sprint-status').textContent(), 'Ready for a run.');
        assert.match(await page.locator('#values').textContent(), /Speed150/);
        assert.deepEqual(errors, []);
    } finally {
        await browser.close();
    }
});
