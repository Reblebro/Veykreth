'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const fs = require('node:fs');
const path = require('node:path');
const html = fs.readFileSync(path.join(__dirname, '../../docs/index.html'), 'utf8');
const script = html.match(/<script>([\s\S]+?)<\/script>/);
assert.ok(script, 'Workbench script must exist');
const context = vm.createContext({});
vm.runInContext(script[1], context);
const make = () => vm.runInContext('({lab:createLab(),sprint:createDeliverySprint(),drive:driveWithDeliverySprint})', context);

test('baseline vehicle cannot complete the four-drive route', () => {
    const { lab, sprint, drive } = make();
    sprint.start();
    for (let n = 0; n < 4; n++) drive(lab, sprint);
    assert.equal(sprint.snapshot().phase, 'lost');
    assert.equal(sprint.snapshot().distance, 80);
    drive(lab, sprint);
    assert.equal(sprint.snapshot().distance, 80);
});

test('changing the declared speed value affects gameplay on the next drive', () => {
    const { lab, sprint, drive } = make();
    sprint.start();
    lab.edit('speed', 150);
    drive(lab, sprint);
    assert.equal(sprint.snapshot().distance, 150);
    drive(lab, sprint);
    assert.equal(sprint.snapshot().phase, 'won');
    assert.equal(sprint.snapshot().drives, 2);
    assert.equal(lab.snapshot().state.energy, 80);
});

test('distance edits do not give credit; frozen distance does not advance', () => {
    const { lab, sprint, drive } = make();
    sprint.start();
    lab.edit('distance', 80_000);
    assert.equal(sprint.snapshot().distance, 0);
    lab.freeze('distance');
    drive(lab, sprint);
    assert.equal(sprint.snapshot().distance, 0);
    assert.equal(lab.snapshot().state.distance, 80_000);
    assert.equal(sprint.snapshot().drives, 1);
});

test('a depleted vehicle does not spend a drive; restart clears sprint progress only', () => {
    const { lab, sprint, drive } = make();
    lab.edit('energy', 0);
    sprint.start();
    assert.equal(drive(lab, sprint), 'Recharge required');
    assert.equal(sprint.snapshot().drives, 0);
    lab.recharge();
    drive(lab, sprint);
    assert.equal(sprint.snapshot().distance, 20);
    sprint.start();
    assert.equal(sprint.snapshot().distance, 0);
    assert.equal(lab.snapshot().state.energy, 90);
});
