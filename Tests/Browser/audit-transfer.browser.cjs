'use strict';

const assert = require('node:assert/strict');
const { once } = require('node:events');
const { readFile } = require('node:fs/promises');
const { createServer } = require('node:http');
const { resolve } = require('node:path');
const { before, after, test } = require('node:test');
const { chromium } = require('playwright');

let browser, server, url;
before(async () => {
    const body = await readFile(resolve(__dirname, '../../docs/index.html'));
    server = createServer((req, res) => {
        if (req.url !== '/') return res.writeHead(404).end();
        res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(body);
    });
    server.listen(0, '127.0.0.1');
    await once(server, 'listening');
    url = 'http://127.0.0.1:' + server.address().port;
    const executablePath = process.env.VEYKRETH_CHROMIUM_EXECUTABLE;
    browser = await chromium.launch(executablePath ? { executablePath } : {});
});
after(async () => {
    try { if (browser) await browser.close() }
    finally { if (server?.listening) await new Promise(resolve => server.close(resolve)) }
});

async function visit(t, init, permissions = []) {
    const context = await browser.newContext({
        viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true,
        acceptDownloads: true, permissions,
    });
    const errors = [];
    t.after(async () => {
        await context.close();
        assert.deepEqual(errors, []);
    });
    const page = await context.newPage();
    page.on('pageerror', e => errors.push(e.message));
    if (init) await page.addInitScript(init);
    await page.goto(url);
    await page.locator('#drive').tap();
    return page;
}

async function tapAndWaitForNote(page, id, expected) {
    await page.locator(id).tap();
    await page.waitForFunction(text => document.querySelector('#audit-transfer-note').textContent.includes(text), expected);
}

test('download and actual clipboard contain the same snapshot', {timeout: 30000}, async t => {
    const page = await visit(t, null, ['clipboard-read','clipboard-write']);
    assert.ok(await page.locator('#audit-export').isHidden());
    const [download] = await Promise.all([page.waitForEvent('download'),page.locator('#export').tap()]);
    assert.equal(download.suggestedFilename(),'veykreth-audit.json');
    const content = await readFile(await download.path(),'utf8');
    assert.equal(content, await page.locator('#audit-json').inputValue());
    const exported = JSON.parse(content);
    assert.equal(exported.state.distance,20);
    assert.equal(exported.audit[0].label,'Drive');
    await tapAndWaitForNote(page,'#audit-copy','Audit JSON copied.');
    assert.equal(await page.evaluate(() => navigator.clipboard.readText()), content);
});

test('blocked download and clipboard leave manually selectable JSON', {timeout: 30000}, async t => {
    const page = await visit(t, () => {
        const click = HTMLAnchorElement.prototype.click;
        HTMLAnchorElement.prototype.click = function() {
            if (!this.download) click.call(this);
        };
        Object.defineProperty(navigator,'clipboard',{value:{writeText(){
            return Promise.reject(new DOMException('Denied','NotAllowedError'));
        }}});
        Object.defineProperty(navigator,'canShare',{value:()=>false});
    });
    let downloads = 0;
    page.on('download', () => {downloads++});
    await page.locator('#export').tap();
    assert.match(await page.locator('#audit-transfer-note').textContent(), /Download requested/);
    assert.ok(await page.locator('#audit-share').isHidden());
    await tapAndWaitForNote(page,'#audit-copy','copy it manually');
    const info = await page.locator('#audit-json').evaluate(e => ({
        text: e.value, readOnly: e.readOnly, selection: [e.selectionStart,e.selectionEnd],
    }));
    assert.ok(info.readOnly);
    assert.deepEqual(info.selection,[0,info.text.length]);
    assert.equal(JSON.parse(info.text).state.distance,20);
    assert.equal(downloads,0);
    await page.locator('#reset').tap();
    assert.ok(await page.locator('#audit-export').isHidden());
    assert.equal(await page.locator('#audit-json').inputValue(),'');
});

test('share only opens on request, and cancel leaves all other routes available', {timeout: 30000}, async t => {
    const page = await visit(t, () => {
        HTMLAnchorElement.prototype.click = function(){};
        Object.defineProperty(navigator,'canShare',{value:({files})=>files.length===1});
        window.testShares=[];
        Object.defineProperty(navigator,'share',{value:async({files})=>{
            const [file]=files;
            window.testShares.push({name:file.name,type:file.type,text:await file.text()});
            throw new DOMException('Canceled','AbortError');
        }});
    });
    await page.locator('#export').tap();
    assert.equal(await page.evaluate(() => window.testShares.length),0);
    await tapAndWaitForNote(page,'#audit-share','Share canceled.');
    const [shared] = await page.evaluate(() => window.testShares);
    assert.equal(shared.name,'veykreth-audit.json');
    assert.equal(shared.type,'application/json');
    assert.equal(shared.text,await page.locator('#audit-json').inputValue());
    assert.ok(await page.locator('#audit-copy').isVisible());
    assert.ok(await page.locator('#audit-download').isVisible());
});
