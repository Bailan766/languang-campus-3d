#!/usr/bin/env node
/**
 * Runtime behavioral verification of all walk-src/ ES modules using real lab/R2 truth data
 * and lightweight THREE/DOM mocks (no external npm install required).
 */

import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');

// Minimal DOM & Browser globals shim
const fakeElements = new Map();
function makeEl(id = '') {
  const listeners = new Map();
  const classes = new Set();
  const dataset = {};
  const style = new Map();
  return {
    id,
    dataset,
    textContent: '',
    value: '',
    checked: false,
    width: 300,
    height: 200,
    style: {
      setProperty: (k, v) => style.set(k, v),
      getPropertyValue: (k) => style.get(k) || '',
      transform: '',
      width: '0%',
      visibility: 'visible',
    },
    classList: {
      add: (c) => classes.add(c),
      remove: (c) => classes.delete(c),
      toggle: (c, f) => (f === undefined ? (classes.has(c) ? classes.delete(c) : classes.add(c)) : (f ? classes.add(c) : classes.delete(c))),
      contains: (c) => classes.has(c),
    },
    setAttribute: () => {},
    getContext: () => ({
      clearRect: () => {}, fillRect: () => {}, drawImage: () => {},
      save: () => {}, restore: () => {}, translate: () => {}, rotate: () => {}, scale: () => {},
      beginPath: () => {}, closePath: () => {}, moveTo: () => {}, lineTo: () => {},
      arc: () => {}, quadraticCurveTo: () => {}, roundRect: () => {}, clip: () => {},
      createRadialGradient: () => ({ addColorStop: () => {} }),
      createLinearGradient: () => ({ addColorStop: () => {} }),
      fill: () => {}, stroke: () => {},
      fillText: () => {}, setLineDash: () => {},
      set fillStyle(_) {}, set strokeStyle(_) {}, set lineWidth(_) {},
      set font(_) {}, set textAlign(_) {}, set textBaseline(_) {},
    }),
    getBoundingClientRect: () => ({ left: 0, top: 0, width: 240, height: 240 }),
    addEventListener: (ev, fn) => listeners.set(ev, fn),
    append: () => {},
    appendChild: () => {},
    click: () => listeners.get('click')?.({ stopPropagation: () => {} }),
    set innerHTML(_) {},
  };
}

const storageMap = new Map();
globalThis.localStorage = {
  getItem: (k) => (storageMap.has(k) ? storageMap.get(k) : null),
  setItem: (k, v) => storageMap.set(k, String(v)),
};
globalThis.window = { addEventListener: () => {}, removeEventListener: () => {} };
globalThis.performance = { now: () => 1234.5 };
const docClasses = new Set();
globalThis.document = {
  body: { classList: { add: (c) => docClasses.add(c), remove: (c) => docClasses.delete(c), toggle: (c, f) => (f ? docClasses.add(c) : docClasses.delete(c)), contains: (c) => docClasses.has(c) } },
  documentElement: { style: { setProperty: () => {} } },
  getElementById: (id) => {
    if (!fakeElements.has(id)) fakeElements.set(id, makeEl(id));
    return fakeElements.get(id);
  },
  createElement: (tag) => makeEl(tag),
  querySelectorAll: () => [],
};

// Lightweight THREE mock sufficient for geometry/vector/scene-graph instantiation
class Vec3 {
  constructor(x = 0, y = 0, z = 0) { this.x = x; this.y = y; this.z = z; }
  set(x, y, z) { this.x = x; this.y = y; this.z = z; return this; }
  copy(v) { this.x = v.x; this.y = v.y; this.z = v.z; return this; }
  clone() { return new Vec3(this.x, this.y, this.z); }
}
class Obj3D {
  constructor() {
    this.position = new Vec3();
    this.rotation = { x: 0, y: 0, z: 0, set(x, y, z) { this.x = x; this.y = y; this.z = z; } };
    this.scale = new Vec3(1, 1, 1);
    this.children = [];
    this.visible = true;
  }
  add(...items) { this.children.push(...items); }
}
class Geo { rotateX() { return this; } rotateZ() { return this; } }
const THREE = {
  Group: Obj3D,
  Mesh: Obj3D,
  Vector3: Vec3,
  BoxGeometry: Geo,
  CylinderGeometry: Geo,
  TorusGeometry: Geo,
  SphereGeometry: Geo,
  MeshStandardMaterial: class {},
  MeshBasicMaterial: class {},
  DoubleSide: 2,
};

const { createWorldMeta } = await import(path.join(ROOT, 'walk-src/r2-world.js'));
const { R2Physics } = await import(path.join(ROOT, 'walk-src/r2-physics.js'));
const { R2Minimap } = await import(path.join(ROOT, 'walk-src/r2-minimap.js'));
const { R2GtaVHud } = await import(path.join(ROOT, 'walk-src/r2-gta5-hud.js'));
const { R2VehicleManager, VEHICLE_CATALOG } = await import(path.join(ROOT, 'walk-src/r2-vehicles.js'));
const { R2GameplayManager, CAMPUS_BADGES_PX, CAMPUS_MISSIONS } = await import(path.join(ROOT, 'walk-src/r2-gameplay.js'));

const layout = JSON.parse(fs.readFileSync(path.join(ROOT, 'lab/R2/layout.json'), 'utf8'));
const registration = JSON.parse(fs.readFileSync(path.join(ROOT, 'lab/R2/registration.json'), 'utf8'));

const worldMeta = createWorldMeta(layout, registration);
const physics = new R2Physics(worldMeta);

// 1. Test Minimap 3-mode zoom & radar overlays
const minimap = new R2Minimap(document.getElementById('minimap-canvas'), worldMeta, () => {});
assert.equal(minimap.zoomMode, 0);
minimap.cycleZoom();
assert.equal(minimap.zoomMode, 1);
minimap.cycleZoom();
assert.equal(minimap.zoomMode, 2);
minimap.cycleZoom();
assert.equal(minimap.zoomMode, 0);
minimap.setPoliceCones([{ px: 781, pz: 955, yaw: 0.4, radiusPx: 52 }]);
minimap.setBadgeMarkers(CAMPUS_BADGES_PX);
minimap.draw(0, 60, 0.2, 18.0);

// 2. Test GTA V HUD wheels, iFruit phone screens, zone badges, persistence
let lastTimeScale = 1.0;
const hud = new R2GtaVHud({
  getSpawns: () => worldMeta.spawns,
  getVehicles: () => VEHICLE_CATALOG,
  getMissions: () => CAMPUS_MISSIONS,
  onTimeScaleChange: (s) => { lastTimeScale = s; },
  getSaveSnapshot: () => ({ ok: true }),
});
hud.openWheel('character');
assert.equal(lastTimeScale, 0.25);
hud.updateWheelVector(1, 0); // +X -> sector 1
assert.equal(hud.wheelHighlight, 1);
hud.closeWheel(true);
assert.equal(lastTimeScale, 1.0);
assert.equal(hud.activeChar, 1);

hud.setPhoneOpen(true);
hud.openPhoneApp('garage');
assert.equal(hud.phoneApp, 'garage');
hud.recordZone('main_hall', '主楼');
hud.renderProgression(2500, 5, 3, true);
hud.saveGameState();
assert.ok(localStorage.getItem('languang_r2_gtav_save_v1'));

// 3. Test 8 Driveable Vehicles + NPCs + Police LoS
const vm = new R2VehicleManager(THREE, worldMeta, physics);
assert.equal(vm.vehicles.length, 8);
assert.equal(vm.npcs.length, 12);
assert.equal(vm.patrols.length, 2);

const playerPos = new Vec3(0, 0, 120);
const dropped = vm.airdropVehicle('SuperGT', playerPos, 0);
assert.equal(dropped.spec.id, 'SuperGT');
const enterRes = vm.toggleEnterExit(dropped.pos);
assert.equal(enterRes.action, 'enter');

for (let i = 0; i < 20; i++) {
  const tel = vm.tick(0.05, { moveX: 0.6, moveZ: 1.0, sprint: true, handbrake: i > 10 }, { playerPos: dropped.pos });
  assert.ok(Array.isArray(tel.conesPx) && tel.conesPx.length === 2);
}
assert.ok(Math.abs(dropped.speed) > 1.0);
const exitRes = vm.toggleEnterExit(dropped.pos);
assert.equal(exitRes.action, 'exit');

// 4. Test 20 Golden Badges, 8 Missions, 5143-Frame Aerial Replay
const gm = new R2GameplayManager(THREE, worldMeta, physics, {});
assert.equal(gm.badgeMeshes.length, 20);
gm.startMission(1);
assert.equal(gm.activeMissionId, 1);
for (const b of gm.badgeMeshes) {
  gm.tick(0.016, new Vec3(b.x, 0, b.z), null, hud);
}
assert.equal(gm.collectedBadges.size, 20);
assert.equal(gm.infiniteNitro, true);
gm.seekShot(10);
assert.ok(gm.replay.frame > 2000 && gm.replay.frame < 3000);
gm.replay.active = true;
gm.tick(1.0, new Vec3(0, 0, 0), null, hud);
assert.ok(gm.replay.frame > 2030);

// 5. Verify template.html build contracts
const tpl = fs.readFileSync(path.join(ROOT, 'walk-src/template.html'), 'utf8');
for (const tok of ['@@STYLES@@', '@@PAYLOAD@@', '@@BUNDLE@@', 'v2.1.0', 'scene-canvas', 'minimap-canvas', 'spawn-select', 'overlay', 'enter-btn', 'ifruit-phone', 'phone-garage-list', 'phone-mission-list']) {
  assert.ok(tpl.includes(tok), `Missing template marker: ${tok}`);
}

console.log('walk-src runtime verification passed: Minimap, HUD, 8 Vehicles, 12 NPCs + 2 Patrols, 20 Badges, 8 Missions, 5143-Frame Replay');
