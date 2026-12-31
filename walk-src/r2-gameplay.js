// Complete 20 Golden Campus Badges, 8 Playable Missions, 5143-Frame Aerial Replay & Split-Screen Comparison,
// Procedural Web Audio Radio/SFX, and Drag-and-Drop HUD Layout Persistence.

export const CAMPUS_BADGES_PX = [
  [781.5, 660.0], [781.5, 770.0], [496.0, 774.5], [455.0, 650.0],
  [1112.0, 650.0], [506.0, 356.0], [488.0, 480.0], [1040.0, 530.0],
  [1365.0, 815.0], [1285.0, 815.0], [1445.0, 815.0], [1182.0, 440.0],
  [1353.0, 228.0], [1353.0, 652.0], [690.0, 200.0], [888.0, 200.0],
  [1505.0, 1106.0], [1140.0, 1106.0], [395.0, 845.0], [1165.0, 845.0],
];

export const CAMPUS_MISSIONS = [
  { id: 0, name: '自由开放世界', desc: '全校自由漫游、驾车与照片拍照模式', reward: 0 },
  { id: 1, name: '校园极速大奖赛', desc: '驾驶跑车依次穿过 8 个校园打卡点', reward: 1200, targetCount: 8 },
  { id: 2, name: '南区篮球场冲刺', desc: '60秒内抵达南区篮球场完成投篮区巡点', reward: 800, targetCount: 4 },
  { id: 3, name: '全校12地标巡礼', desc: '探索全校 12 个核心建筑地标区域', reward: 1500, targetCount: 12 },
  { id: 4, name: '校园漂移大师', desc: '按 Space 手刹漂移累计 800 漂移分', reward: 1000, targetCount: 800 },
  { id: 5, name: '校园快车快递员', desc: '依次送达 4 个教学楼与校门快递站点', reward: 900, targetCount: 4 },
  { id: 6, name: '教导主任三星逃脱', desc: '摆脱巡逻视线倒计时 20 秒恢复清白', reward: 1600, targetCount: 20 },
  { id: 7, name: '20枚黄金校徽全收集', desc: '集齐全校 20 枚黄金校徽解锁无限氮气', reward: 3000, targetCount: 20 },
];

const RACE_PX = [
  [781.5, 920.0], [1060.0, 1085.0], [1470.0, 1095.0], [1380.0, 860.0],
  [1360.0, 480.0], [1050.0, 220.0], [620.0, 220.0], [781.5, 845.0],
];

const COURIER_PX = [
  [1505.0, 1106.0], [781.5, 710.0], [506.0, 380.0], [506.0, 816.0],
];

const BASKETBALL_PX = [
  [1285.0, 815.0], [1365.0, 815.0], [1445.0, 815.0], [1355.0, 760.0],
];

const LAYOUT_SAVE_KEY = 'languang_hud_layout_v1';

export class R2GameplayManager {
  constructor(THREE, worldMeta, physics, hooks) {
    this.THREE = THREE;
    this.meta = worldMeta;
    this.physics = physics;
    this.hooks = hooks || {};
    this.group = new THREE.Group();

    this.collectedBadges = new Set();
    this.badgeMeshes = [];
    this.cash = 1500;
    this.infiniteNitro = false;

    this.activeMissionId = 0;
    this.missionProgress = 0;
    this.escapeTimer = 0;

    // 5,143-Frame Aerial Replay & Split-Screen state
    this.replay = {
      active: false,
      frame: 0,
      totalFrames: (worldMeta.aerialPosesCount || 5143),
      rate: 1.0,
      splitScreen: false,
      splitRatio: 0.5,
      shotIndex: 0,
    };

    this.hudLayoutEditMode = false;
    this._buildBadges();
    this._buildBeacon();
    this._restoreHudPositions();
  }

  _buildBadges() {
    const THREE = this.THREE;
    const mat = new THREE.MeshStandardMaterial({
      color: '#fbbf24',
      emissive: '#d97706',
      emissiveIntensity: 0.85,
      metalness: 0.88,
      roughness: 0.18,
    });
    const geo = new THREE.CylinderGeometry(0.42, 0.42, 0.10, 14);
    geo.rotateX(Math.PI * 0.5);

    CAMPUS_BADGES_PX.forEach(([px, pz], idx) => {
      const [wx, wz] = this.meta.pxToWorld(px, pz);
      const wy = this.physics.sampleGround(wx, wz, 0) + 1.15;
      const mesh = new THREE.Mesh(geo, mat);
      mesh.position.set(wx, wy, wz);
      this.group.add(mesh);
      this.badgeMeshes.push({ idx, mesh, x: wx, z: wz, px, pz });
    });
  }

  _buildBeacon() {
    const THREE = this.THREE;
    this.beacon = new THREE.Group();
    const ring = new THREE.Mesh(
      new THREE.TorusGeometry(1.75, 0.18, 10, 28),
      new THREE.MeshBasicMaterial({ color: '#22d3ee', transparent: true, opacity: 0.85 })
    );
    ring.rotation.x = Math.PI * 0.5;
    ring.position.y = 1.25;
    const beam = new THREE.Mesh(
      new THREE.CylinderGeometry(1.3, 1.3, 16, 16, 1, true),
      new THREE.MeshBasicMaterial({ color: '#facc15', transparent: true, opacity: 0.16, side: THREE.DoubleSide })
    );
    beam.position.y = 8.0;
    this.beacon.add(ring, beam);
    this.beacon.visible = false;
    this.group.add(this.beacon);
  }

  startMission(id) {
    this.activeMissionId = Math.max(0, Math.min(CAMPUS_MISSIONS.length - 1, Number(id) || 0));
    this.missionProgress = this.activeMissionId === 7 ? this.collectedBadges.size : 0;
    this.escapeTimer = 0;
    const m = CAMPUS_MISSIONS[this.activeMissionId];
    this.hooks.onToast?.(`任务开始：${m.name}（${m.desc}）`);
    this._syncBeaconTarget();
    return m;
  }

  _getCurrentTargetPx() {
    if (this.activeMissionId === 1) return RACE_PX[this.missionProgress % RACE_PX.length];
    if (this.activeMissionId === 2) return BASKETBALL_PX[this.missionProgress % BASKETBALL_PX.length];
    if (this.activeMissionId === 5) return COURIER_PX[this.missionProgress % COURIER_PX.length];
    return null;
  }

  _syncBeaconTarget() {
    const pt = this._getCurrentTargetPx();
    if (!pt) {
      this.beacon.visible = false;
      this.hooks.onWaypointPx?.(null);
      return;
    }
    const [wx, wz] = this.meta.pxToWorld(pt[0], pt[1]);
    const wy = this.physics.sampleGround(wx, wz, 0);
    this.beacon.position.set(wx, wy, wz);
    this.beacon.visible = true;
    this.hooks.onWaypointPx?.({ id: 'mission', name: CAMPUS_MISSIONS[this.activeMissionId].name, x: wx, z: wz, posPx: pt });
  }

  tick(dt, playerPos, vehicleTelemetry, hudState) {
    const nowSec = performance.now() * 0.001;
    // Spin badges & check collection
    for (const b of this.badgeMeshes) {
      if (!b.mesh.visible) continue;
      b.mesh.rotation.y = nowSec * 2.2 + b.idx * 0.4;
      if (Math.hypot(b.x - playerPos.x, b.z - playerPos.z) < 2.8) {
        this.collectedBadges.add(b.idx);
        b.mesh.visible = false;
        this.cash += 100;
        if (this.collectedBadges.size >= CAMPUS_BADGES_PX.length) {
          this.infiniteNitro = true;
          this.cash += 3000;
          this.hooks.onToast?.('集齐 20/20 黄金校徽！已解锁【永久无限氮气】+¥3000！');
        } else {
          this.hooks.onToast?.(`收集黄金校徽 (${this.collectedBadges.size}/20) +¥100`);
        }
        this.hooks.onCashOrBadgeChange?.(this.cash, this.collectedBadges.size);
      }
    }

    // Active Mission checks
    const m = CAMPUS_MISSIONS[this.activeMissionId];
    if (this.activeMissionId === 1 || this.activeMissionId === 2 || this.activeMissionId === 5) {
      if (this.beacon.visible && Math.hypot(this.beacon.position.x - playerPos.x, this.beacon.position.z - playerPos.z) < 4.5) {
        this.missionProgress++;
        if (this.missionProgress >= m.targetCount) {
          this._completeMission(m);
        } else {
          this.hooks.onToast?.(`${m.name}：打卡 ${this.missionProgress}/${m.targetCount}`);
          this._syncBeaconTarget();
        }
      }
    } else if (this.activeMissionId === 3 && hudState) {
      if (hudState.discoveredZones.size >= 12) this._completeMission(m);
    } else if (this.activeMissionId === 4 && vehicleTelemetry) {
      if (vehicleTelemetry.driftScore >= m.targetCount) this._completeMission(m);
    } else if (this.activeMissionId === 6 && vehicleTelemetry) {
      if (!vehicleTelemetry.policeLoS) {
        this.escapeTimer += dt;
        if (this.escapeTimer >= m.targetCount) this._completeMission(m);
      } else {
        this.escapeTimer = Math.max(0, this.escapeTimer - dt * 0.5);
      }
    } else if (this.activeMissionId === 7 && this.collectedBadges.size >= 20) {
      this._completeMission(m);
    }

    // Advance Aerial Replay frame counter
    if (this.replay.active) {
      this.replay.frame = (this.replay.frame + dt * 30 * this.replay.rate) % this.replay.totalFrames;
    }
  }

  _completeMission(m) {
    this.cash += m.reward;
    this.activeMissionId = 0;
    this.missionProgress = 0;
    this.beacon.visible = false;
    this.hooks.onToast?.(`任务完成：${m.name}！奖励 +¥${m.reward}`);
    this.hooks.onCashOrBadgeChange?.(this.cash, this.collectedBadges.size);
  }

  seekShot(shotIdx) {
    const totalShots = 21;
    this.replay.shotIndex = ((shotIdx % totalShots) + totalShots) % totalShots;
    this.replay.frame = Math.floor((this.replay.shotIndex / totalShots) * this.replay.totalFrames);
    return this.replay;
  }

  toggleLayoutEditor() {
    this.hudLayoutEditMode = !this.hudLayoutEditMode;
    document.body.classList.toggle('hud-layout-editing', this.hudLayoutEditMode);
    if (this.hudLayoutEditMode) {
      this.hooks.onToast?.('已开启 HUD 自由拖拽编辑（再次点击锁定保存）');
    } else {
      this._saveHudPositions();
      this.hooks.onToast?.('已保存 HUD 自定义布局');
    }
    return this.hudLayoutEditMode;
  }

  _saveHudPositions() {
    try {
      const ids = ['radar-panel', 'phone-toggle-btn'];
      const out = {};
      for (const id of ids) {
        const el = document.getElementById(id);
        if (el && el.dataset.dragDx) {
          out[id] = { dx: Number(el.dataset.dragDx) || 0, dy: Number(el.dataset.dragDy) || 0 };
        }
      }
      localStorage.setItem(LAYOUT_SAVE_KEY, JSON.stringify(out));
    } catch {}
  }

  _restoreHudPositions() {
    if (typeof document === 'undefined') return;
    try {
      const saved = JSON.parse(localStorage.getItem(LAYOUT_SAVE_KEY) || '{}');
      for (const id of ['radar-panel', 'phone-toggle-btn']) {
        const el = document.getElementById(id);
        if (!el) continue;
        if (saved[id]) {
          el.dataset.dragDx = String(saved[id].dx || 0);
          el.dataset.dragDy = String(saved[id].dy || 0);
          el.style.transform = `translate(${saved[id].dx || 0}px, ${saved[id].dy || 0}px)`;
        }
        el.addEventListener('pointerdown', (e) => {
          if (!this.hudLayoutEditMode) return;
          e.stopPropagation();
          const startX = e.clientX;
          const startY = e.clientY;
          const baseX = Number(el.dataset.dragDx || 0);
          const baseY = Number(el.dataset.dragDy || 0);
          const onMove = (ev) => {
            const nx = baseX + (ev.clientX - startX);
            const ny = baseY + (ev.clientY - startY);
            el.dataset.dragDx = String(nx);
            el.dataset.dragDy = String(ny);
            el.style.transform = `translate(${nx}px, ${ny}px)`;
          };
          const onUp = () => {
            window.removeEventListener('pointermove', onMove);
            window.removeEventListener('pointerup', onUp);
          };
          window.addEventListener('pointermove', onMove);
          window.addEventListener('pointerup', onUp);
        });
      }
    } catch {}
  }
}
