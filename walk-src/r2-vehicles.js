// Driveable 8-Vehicle Campus System + LGZX Winter-Uniform Student NPCs + Police LoS Patrols
// Aligns 1:1 with Unreal CampusVehicleCore.h & Godot vehicle_system.gd.

export const VEHICLE_CATALOG = [
  { id: 'SuperGT', name: '蓝光超跑 GT', maxSpd: 38, accel: 16, grip: 0.42, color: '#e11d48', nitro: true, px: 845, pz: 1098 },
  { id: 'MuscleCar', name: '美式肌肉车', maxSpd: 34, accel: 15, grip: 0.34, color: '#f97316', nitro: true, px: 985, pz: 350 },
  { id: 'PoliceCruiser', name: '校园巡逻警车', maxSpd: 35, accel: 14, grip: 0.48, color: '#1e3a8a', nitro: false, police: true, px: 1445, pz: 1106 },
  { id: 'SchoolBus', name: '蓝光校巴', maxSpd: 22, accel: 7, grip: 0.64, color: '#eab308', nitro: false, w: 2.4, len: 7.4, h: 2.7, px: 480, pz: 1095 },
  { id: 'EScooter', name: '校园小电驴', maxSpd: 16, accel: 10, grip: 0.60, color: '#38bdf8', nitro: false, w: 0.72, len: 1.75, h: 1.05, px: 640, pz: 820 },
  { id: 'RoadRacer', name: '公路竞速摩托', maxSpd: 33, accel: 14, grip: 0.50, color: '#22c55e', nitro: false, w: 0.78, len: 2.15, h: 1.15, px: 1185, pz: 760 },
  { id: 'Infernus', name: '烈焰超级跑车', maxSpd: 42, accel: 18, grip: 0.39, color: '#a855f7', nitro: true, px: 1120, pz: 880 },
  { id: 'Cheetah', name: '猎豹赛道跑车', maxSpd: 40, accel: 17, grip: 0.44, color: '#06b6d4', nitro: true, px: 880, pz: 850 },
];

export class R2VehicleManager {
  constructor(THREE, worldMeta, physics) {
    this.THREE = THREE;
    this.meta = worldMeta;
    this.physics = physics;
    this.group = new THREE.Group();
    this.vehicles = [];
    this.activeVehicle = null;
    this.npcs = [];
    this.patrols = [];
    this.driftSessionScore = 0;

    this._buildParkedVehicles();
    this._buildCampusNpcs();
  }

  _createVehicleMesh(spec) {
    const THREE = this.THREE;
    const g = new THREE.Group();
    const w = spec.w || 1.92;
    const len = spec.len || 4.35;
    const h = spec.h || 1.28;

    const bodyMat = new THREE.MeshStandardMaterial({ color: spec.color, roughness: 0.28, metalness: 0.55 });
    const glassMat = new THREE.MeshStandardMaterial({ color: '#142030', roughness: 0.14, metalness: 0.8 });
    const wheelMat = new THREE.MeshStandardMaterial({ color: '#181a1f', roughness: 0.85 });

    const chassis = new THREE.Mesh(new THREE.BoxGeometry(w, h * 0.52, len), bodyMat);
    chassis.position.y = h * 0.44;
    chassis.castShadow = true;
    g.add(chassis);

    if (len > 2.5) {
      const cabin = new THREE.Mesh(new THREE.BoxGeometry(w * 0.84, h * 0.44, len * 0.48), glassMat);
      cabin.position.set(0, h * 0.82, -len * 0.04);
      g.add(cabin);
    }

    const wheelGeo = new THREE.CylinderGeometry(0.32, 0.32, 0.22, 12);
    wheelGeo.rotateZ(Math.PI * 0.5);
    const wheels = [];
    const wx = w * 0.47;
    const wz = len * 0.32;
    for (const [x, z] of [[-wx, wz], [wx, wz], [-wx, -wz], [wx, -wz]]) {
      const wm = new THREE.Mesh(wheelGeo, wheelMat);
      wm.position.set(x, 0.32, z);
      g.add(wm);
      wheels.push(wm);
    }

    let sirenBars = null;
    if (spec.police) {
      const red = new THREE.Mesh(
        new THREE.BoxGeometry(0.45, 0.12, 0.22),
        new THREE.MeshBasicMaterial({ color: '#ef4444' })
      );
      red.position.set(-0.26, h + 0.08, 0);
      const blue = new THREE.Mesh(
        new THREE.BoxGeometry(0.45, 0.12, 0.22),
        new THREE.MeshBasicMaterial({ color: '#3b82f6' })
      );
      blue.position.set(0.26, h + 0.08, 0);
      g.add(red, blue);
      sirenBars = { red, blue };
    }

    return { group: g, chassis, wheels, sirenBars };
  }

  _buildParkedVehicles() {
    for (const spec of VEHICLE_CATALOG) {
      const [wx, wz] = this.meta.pxToWorld(spec.px, spec.pz);
      const wy = this.physics.sampleGround(wx, wz, 0);
      const meshInfo = this._createVehicleMesh(spec);
      meshInfo.group.position.set(wx, wy, wz);
      this.group.add(meshInfo.group);

      this.vehicles.push({
        spec,
        ...meshInfo,
        pos: new this.THREE.Vector3(wx, wy, wz),
        yaw: 0,
        speed: 0,
        lateralSlip: 0,
        nitro: 1.0,
        handbrake: false,
        burnout: false,
        nitroActive: false,
        rollRad: 0,
        pitchRad: 0,
      });
    }
  }

  _buildCampusNpcs() {
    const THREE = this.THREE;
    // Authentic Photo 66 LGZX navy-white-yellow winter uniform + patrol officers
    const torsoMat = new THREE.MeshStandardMaterial({ color: '#1b3554', roughness: 0.72 });
    const trimMat = new THREE.MeshStandardMaterial({ color: '#facc15', roughness: 0.55 });
    const pantsMat = new THREE.MeshStandardMaterial({ color: '#f1f5f9', roughness: 0.78 });
    const policeMat = new THREE.MeshStandardMaterial({ color: '#0f172a', roughness: 0.6 });
    const headMat = new THREE.MeshStandardMaterial({ color: '#f5cfa8', roughness: 0.65 });

    const bodyGeo = new THREE.BoxGeometry(0.46, 0.66, 0.28);
    const stripeGeo = new THREE.BoxGeometry(0.48, 0.10, 0.29);
    const legsGeo = new THREE.BoxGeometry(0.38, 0.78, 0.24);
    const headGeo = new THREE.SphereGeometry(0.16, 10, 8);

    const npcAnchors = [
      [781, 710], [720, 790], [840, 790], [640, 680], [920, 680], [506, 800],
      [1050, 790], [1160, 710], [506, 390], [680, 440], [900, 440], [1340, 830],
    ];
    npcAnchors.forEach(([px, pz], idx) => {
      const [wx, wz] = this.meta.pxToWorld(px, pz);
      const wy = this.physics.sampleGround(wx, wz, 0);
      const g = new THREE.Group();
      const legs = new THREE.Mesh(legsGeo, pantsMat);
      legs.position.y = 0.39;
      const torso = new THREE.Mesh(bodyGeo, torsoMat);
      torso.position.y = 1.08;
      const trim = new THREE.Mesh(stripeGeo, trimMat);
      trim.position.y = 1.12;
      const head = new THREE.Mesh(headGeo, headMat);
      head.position.y = 1.58;
      g.add(legs, torso, trim, head);
      g.position.set(wx, wy, wz);
      this.group.add(g);
      this.npcs.push({
        group: g,
        anchorX: wx,
        anchorZ: wz,
        phase: idx * 0.9,
        radius: 6.5 + (idx % 3) * 3.0,
        panicked: false,
        x: wx,
        z: wz,
      });
    });

    // 2 Campus Police Patrols with minimap LoS Cones
    for (const [px, pz, radius] of [[781, 955, 18], [1320, 1095, 24]]) {
      const [wx, wz] = this.meta.pxToWorld(px, pz);
      const wy = this.physics.sampleGround(wx, wz, 0);
      const g = new THREE.Group();
      const body = new THREE.Mesh(bodyGeo, policeMat);
      body.position.y = 1.08;
      const head = new THREE.Mesh(headGeo, headMat);
      head.position.y = 1.58;
      const legs = new THREE.Mesh(legsGeo, policeMat);
      legs.position.y = 0.39;
      g.add(legs, body, head);
      g.position.set(wx, wy, wz);
      this.group.add(g);
      this.patrols.push({
        group: g,
        anchorX: wx,
        anchorZ: wz,
        radius,
        phase: px * 0.01,
        x: wx,
        z: wz,
        yaw: 0,
      });
    }
  }

  airdropVehicle(kindId, playerPos, playerYaw) {
    const target = this.vehicles.find((v) => v.spec.id === kindId) || this.vehicles[0];
    if (!target) return null;
    const fx = -Math.sin(playerYaw);
    const fz = -Math.cos(playerYaw);
    const x = playerPos.x + fx * 4.5;
    const z = playerPos.z + fz * 4.5;
    const y = this.physics.sampleGround(x, z, 0);
    target.pos.set(x, y, z);
    target.yaw = playerYaw;
    target.speed = 0;
    target.lateralSlip = 0;
    target.group.position.copy(target.pos);
    target.group.rotation.set(0, target.yaw, 0);
    return target;
  }

  toggleEnterExit(playerPos, maxDist = 4.6) {
    if (this.activeVehicle) {
      const v = this.activeVehicle;
      this.activeVehicle = null;
      v.handbrake = false;
      v.burnout = false;
      v.nitroActive = false;
      const rightX = Math.cos(v.yaw);
      const rightZ = -Math.sin(v.yaw);
      const exitX = v.pos.x - rightX * 2.1;
      const exitZ = v.pos.z - rightZ * 2.1;
      const exitY = this.physics.sampleGround(exitX, exitZ, 0);
      return { action: 'exit', vehicle: v, pos: new this.THREE.Vector3(exitX, exitY, exitZ) };
    }
    let nearest = null;
    let bestD = maxDist;
    for (const v of this.vehicles) {
      const d = Math.hypot(v.pos.x - playerPos.x, v.pos.z - playerPos.z);
      if (d < bestD) {
        bestD = d;
        nearest = v;
      }
    }
    if (!nearest) return { action: 'none' };
    this.activeVehicle = nearest;
    return { action: 'enter', vehicle: nearest, pos: nearest.pos.clone() };
  }

  tick(dt, input, opts = {}) {
    const safeDt = Math.min(0.05, Math.max(0.001, dt));
    const infNitro = !!opts.infiniteNitro;
    const playerPos = opts.playerPos;

    // 1. Update active driven vehicle
    if (this.activeVehicle) {
      const v = this.activeVehicle;
      const s = v.spec;
      const throttle = Math.max(0, input.moveZ || 0);
      const brake = Math.max(0, -(input.moveZ || 0));
      const steer = -(input.moveX || 0);
      v.handbrake = !!input.handbrake;
      v.nitroActive = (s.nitro || infNitro) && !!input.sprint && throttle > 0.1 && (infNitro || v.nitro > 0.02);
      v.burnout = throttle > 0.5 && brake > 0.5 && Math.abs(v.speed) < 2.5;

      if (v.nitroActive && !infNitro) v.nitro = Math.max(0, v.nitro - 0.25 * safeDt);
      else v.nitro = Math.min(1, v.nitro + 0.08 * safeDt);

      const accelMult = v.nitroActive ? 1.55 : 1.0;
      const topSpd = s.maxSpd * (v.nitroActive ? 1.24 : 1.0);
      if (v.burnout) {
        v.speed *= Math.max(0, 1 - 6 * safeDt);
      } else {
        v.speed += (throttle * s.accel * accelMult - brake * s.accel * 1.15) * safeDt;
        if (v.handbrake) v.speed *= Math.max(0, 1 - 1.5 * safeDt);
        else if (throttle < 0.05 && brake < 0.05) v.speed *= Math.max(0, 1 - 0.45 * safeDt);
        v.speed = Math.max(-topSpd * 0.35, Math.min(topSpd, v.speed));
      }

      const steerFactor = Math.min(1, Math.abs(v.speed) / 5.5) * (v.speed >= 0 ? 1 : -1);
      const driftTurn = v.handbrake ? 1.48 : 1.0;
      v.yaw += steer * 1.85 * steerFactor * driftTurn * safeDt;

      const slipTarget = steer * v.speed * (v.handbrake ? 1 - s.grip : 0.08);
      v.lateralSlip += (slipTarget - v.lateralSlip) * Math.min(1, 6.5 * safeDt);
      if (v.handbrake && Math.abs(v.speed) > 8.0 && Math.abs(steer) > 0.2) {
        this.driftSessionScore += Math.round(Math.abs(v.speed) * safeDt * 14);
      }

      const fwdX = -Math.sin(v.yaw);
      const fwdZ = -Math.cos(v.yaw);
      const rgtX = Math.cos(v.yaw);
      const rgtZ = -Math.sin(v.yaw);
      const stepDx = (fwdX * v.speed + rgtX * v.lateralSlip * 0.3) * safeDt;
      const stepDz = (fwdZ * v.speed + rgtZ * v.lateralSlip * 0.3) * safeDt;
      const oldX = v.pos.x;
      const oldZ = v.pos.z;
      this.physics.resolveHorizontal(v.pos, stepDx, stepDz);
      const actualMove = Math.hypot(v.pos.x - oldX, v.pos.z - oldZ);
      if (Math.hypot(stepDx, stepDz) > 0.05 && actualMove < Math.hypot(stepDx, stepDz) * 0.5) {
        v.speed *= 0.45;
      }
      v.pos.y = this.physics.sampleGround(v.pos.x, v.pos.z, v.pos.y);
      v.group.position.copy(v.pos);
      v.group.rotation.y = v.yaw;

      const targetRoll = Math.max(-0.14, Math.min(0.14, steer * (v.speed / 24) * 0.14));
      v.rollRad += (targetRoll - v.rollRad) * Math.min(1, 9 * safeDt);
      v.chassis.rotation.z = v.rollRad;
      for (const wm of v.wheels) {
        wm.rotation.x += (v.speed * safeDt) / 0.32;
      }
    }

    // 2. Animate police sirens & patrol units
    const nowSec = performance.now() * 0.001;
    for (const v of this.vehicles) {
      if (v.sirenBars) {
        const phase = Math.floor(nowSec * 6) % 2 === 0;
        v.sirenBars.red.visible = phase;
        v.sirenBars.blue.visible = !phase;
      }
    }

    for (const n of this.npcs) {
      const distPlayer = playerPos ? Math.hypot(n.x - playerPos.x, n.z - playerPos.z) : 99;
      n.panicked = this.activeVehicle && Math.abs(this.activeVehicle.speed) > 12 && distPlayer < 9.0;
      n.phase += safeDt * (n.panicked ? 2.4 : 0.68);
      n.x = n.anchorX + Math.cos(n.phase) * n.radius;
      n.z = n.anchorZ + Math.sin(n.phase * 0.8) * (n.radius * 0.65);
      n.group.position.x = n.x;
      n.group.position.z = n.z;
    }

    let policeLoS = false;
    const conesPx = [];
    const worldToPx = (wx, wz) => [
      this.meta.originPx[0] + wx / this.meta.mPerPx,
      this.meta.originPx[1] + wz / this.meta.mPerPx,
    ];
    for (const p of this.patrols) {
      p.phase += safeDt * 0.45;
      const nx = p.anchorX + Math.cos(p.phase) * p.radius;
      const nz = p.anchorZ + Math.sin(p.phase) * (p.radius * 0.55);
      p.yaw = Math.atan2(nx - p.x, nz - p.z);
      p.x = nx;
      p.z = nz;
      p.group.position.x = nx;
      p.group.position.z = nz;
      p.group.rotation.y = p.yaw;

      const [px, pz] = worldToPx(nx, nz);
      conesPx.push({ px, pz, yaw: p.yaw, radiusPx: 52 });

      if (playerPos) {
        const dx = playerPos.x - p.x;
        const dz = playerPos.z - p.z;
        const d = Math.hypot(dx, dz);
        if (d < 22.0) {
          const dot = (dx * Math.sin(p.yaw) + dz * Math.cos(p.yaw)) / Math.max(0.01, d);
          if (dot > 0.65) policeLoS = true;
        }
      }
    }

    return {
      policeLoS,
      conesPx,
      speedMs: this.activeVehicle ? Math.abs(this.activeVehicle.speed) : 0,
      driftScore: this.driftSessionScore,
    };
  }
}
