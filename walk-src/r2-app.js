import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { createWorldMeta } from './r2-world.js';
import { R2Physics } from './r2-physics.js';
import { R2Controls } from './r2-controls.js';
import { R2Environment } from './r2-environment.js';
import { R2Minimap } from './r2-minimap.js';
import { R2GtaVHud } from './r2-gta5-hud.js';
import { applyR2Realism, detectGpuProfile } from './r2-realism.js';
import { buildR2CampusDetails } from './r2-details.js';
import { R2StudentAvatar } from './r2-character.js';
import { R2VehicleManager, VEHICLE_CATALOG } from './r2-vehicles.js';
import { R2GameplayManager, CAMPUS_BADGES_PX, CAMPUS_MISSIONS } from './r2-gameplay.js';

const SPEED_TIERS = [
  { id: 'stroll', label: '漫步', walk: 2.6, sprint: 6.2, fly: 20 },
  { id: 'jog', label: '快走', walk: 4.8, sprint: 9.5, fly: 34 },
  { id: 'tour', label: '巡游', walk: 11.0, sprint: 18.5, fly: 62 },
];

const $ = (id) => document.getElementById(id);

function headingLabel(yaw) {
  const deg = (((-yaw * 180) / Math.PI) % 360 + 360) % 360;
  const dirs = ['北 N', '东北 NE', '东 E', '东南 SE', '南 S', '西南 SW', '西 W', '西北 NW'];
  const idx = Math.round(deg / 45) % 8;
  return { deg: Math.round(deg), label: dirs[idx] };
}

async function decodeModelBytes() {
  const payload = window.__R2_PAYLOAD__;
  if (payload?.modelGzipBase64) {
    const binStr = atob(payload.modelGzipBase64);
    const gz = new Uint8Array(binStr.length);
    for (let i = 0; i < binStr.length; i++) gz[i] = binStr.charCodeAt(i);
    if (gz[0] === 31 && gz[1] === 139 && typeof DecompressionStream === 'function') {
      const stream = new Blob([gz]).stream().pipeThrough(new DecompressionStream('gzip'));
      return new Uint8Array(await new Response(stream).arrayBuffer());
    }
    return gz;
  }
  const url = payload?.modelUrl || './campus-r2.glb.gz';
  const res = await fetch(url);
  if (!res.ok) throw new Error(`模型加载失败 (${res.status})`);
  const buf = new Uint8Array(await res.arrayBuffer());
  if (buf[0] === 31 && buf[1] === 139 && typeof DecompressionStream === 'function') {
    const stream = new Blob([buf]).stream().pipeThrough(new DecompressionStream('gzip'));
    return new Uint8Array(await new Response(stream).arrayBuffer());
  }
  return buf;
}

async function loadMetadata() {
  const payload = window.__R2_PAYLOAD__;
  if (payload?.layout && payload?.registration) {
    return {
      layout: payload.layout,
      registration: payload.registration,
      trees: payload.trees || [],
    };
  }
  const [layout, registration, trees] = await Promise.all([
    fetch('./layout.json').then((r) => r.json()),
    fetch('./registration.json').then((r) => r.json()),
    fetch('./r2-trees-data.json').then((r) => (r.ok ? r.json() : [])).catch(() => []),
  ]);
  return { layout, registration, trees };
}

async function boot() {
  const canvas = $('scene-canvas');
  const overlay = $('overlay');
  const statusEl = $('load-status');
  const enterBtn = $('enter-btn');

  // Request dedicated high-performance GPU explicitly
  const gl = canvas.getContext('webgl2', {
    antialias: true,
    powerPreference: 'high-performance',
    desynchronized: false,
  });
  if (!gl) {
    statusEl.textContent = '当前浏览器未启用 WebGL 2，请使用最新版 Edge 或 Chrome 打开。';
    return;
  }

  const gpuProfile = detectGpuProfile(gl);
  const gpuBadge = $('gpu-tag');
  if (gpuBadge) {
    gpuBadge.textContent = gpuProfile.tier === 'dgpu'
      ? `独显 ${gpuProfile.shortName}`
      : gpuProfile.tier === 'software'
        ? '软渲 WebGL'
        : `核显 ${gpuProfile.shortName}`;
    gpuBadge.style.color = gpuProfile.tier === 'dgpu' ? '#7cf2a6' : gpuProfile.tier === 'software' ? '#ff9d82' : '#f6d57a';
    gpuBadge.title = `当前 WebGL 显卡：${gpuProfile.raw}`;
  }

  statusEl.textContent = `已识别显卡：${gpuProfile.shortName} · 正在读取校园布局参数…`;
  const { layout, registration, trees } = await loadMetadata();
  const worldMeta = createWorldMeta(layout, registration);
  const physics = new R2Physics(worldMeta);

  const renderer = new THREE.WebGLRenderer({ canvas, context: gl, antialias: true, powerPreference: 'high-performance' });
  renderer.outputColorSpace = THREE.SRGBColorSpace;
  const scene = new THREE.Scene();
  const camera = new THREE.PerspectiveCamera(62, window.innerWidth / window.innerHeight, 0.15, 3600);
  camera.rotation.order = 'YXZ';

  const env = new R2Environment(scene, renderer);

  statusEl.textContent = '正在解压并加载 R2 全校三维模型…';
  const glbBytes = await decodeModelBytes();
  const gltf = await new GLTFLoader().parseAsync(glbBytes.buffer, '');
  const root = gltf.scene;
  scene.add(root);

  physics.attachScene(root);

  const realism = await applyR2Realism({
    scene,
    root,
    renderer,
    payload: window.__R2_PAYLOAD__ || {},
    treesData: trees,
    gpuProfile,
    onProgress: (msg) => { statusEl.textContent = msg; },
  });

  statusEl.textContent = '正在装配实拍级校园地标、蓝光校服角色与双视角相机…';
  const details = buildR2CampusDetails(scene, worldMeta);
  const avatar = new R2StudentAvatar(scene);

  // Auto-select Ultra High-Precision when dedicated GPU (NVIDIA/AMD) is active!
  const initialQuality = gpuProfile.recommendedQuality;
  $('quality-select').value = initialQuality;
  env.setQuality(initialQuality);
  realism.setQuality(initialQuality);

  const state = {
    mode: 'walk',       // 'walk' | 'fly'
    perspective: '1p',  // '1p' | '3p'
    tpDistance: 4.0,    // third-person boom distance (2.2m .. 8.5m)
    pos: new THREE.Vector3(0, 0.12, 58),
    velY: 0,
    onGround: true,
    yaw: 0,
    pitch: 0.05,
    charYaw: 0,
    moveSpeed: 0,
    bobPhase: 0,
    bobEnabled: true,
    speedTier: 0,
    hudHidden: false,
    treeMode: realism.hasRealTrees ? 'real' : 'r2',
    showDetails: true,
    showOutside: true,
    lastZoneKey: '',
    currentSpawnId: 'plaza',
    timeScale: 1.0,
    skySwitchTimer: 0,
  };

  const minimap = new R2Minimap($('minimap-canvas'), worldMeta, (spawnId) => {
    teleport(spawnId);
  });

  const vehicles = new R2VehicleManager(THREE, worldMeta, physics);
  scene.add(vehicles.group);

  let wantedHeat = 0;
  let wantedStars = 0;
  let gtaHud = null;

  const gameplay = new R2GameplayManager(THREE, worldMeta, physics, {
    onToast: (msg) => gtaHud?.showToast(msg),
    onWaypointPx: (wp) => {
      minimap.setWaypoint(wp);
      minimap.draw(state.pos.x, state.pos.z, state.yaw, state.moveSpeed);
    },
    onCashOrBadgeChange: (cash, badgeCnt) => gtaHud?.renderProgression(cash, badgeCnt, wantedStars, false),
  });
  scene.add(gameplay.group);
  minimap.setBadgeMarkers(CAMPUS_BADGES_PX);

  function toggleVehicleDrive() {
    const res = vehicles.toggleEnterExit(state.pos);
    if (res.action === 'enter') {
      state.mode = 'walk';
      setPerspective('3p');
      state.tpDistance = Math.max(state.tpDistance, 5.4);
      state.pos.copy(res.pos);
      avatar.setVisible?.(false);
      gtaHud?.showToast(`上车驾驶：${res.vehicle.spec.name}（Shift 氮气 / Space 漂移 / F 下车）`);
    } else if (res.action === 'exit') {
      state.pos.copy(res.pos);
      avatar.setVisible?.(true);
      camera.fov = 62;
      camera.updateProjectionMatrix();
      gtaHud?.showToast('已下车步行');
    } else {
      gtaHud?.showToast('附近无载具（可用 iFruit 车库空投召唤）');
    }
  }

  gtaHud = new R2GtaVHud({
    getSpawns: () => worldMeta.spawns,
    getVehicles: () => VEHICLE_CATALOG,
    getMissions: () => CAMPUS_MISSIONS,
    onTeleport: (spawnId) => {
      teleport(spawnId);
      enterWalk();
    },
    onSetWaypoint: (spawnId) => {
      const target = worldMeta.spawns.find((s) => s.id === spawnId);
      minimap.setWaypoint(target || null);
      minimap.draw(state.pos.x, state.pos.z, state.yaw, state.moveSpeed);
    },
    onAirdropVehicle: (kindId) => {
      const spawned = vehicles.airdropVehicle(kindId, state.pos, state.yaw);
      if (spawned) gtaHud?.showToast(`已空投载具：${spawned.spec.name}（按 F 上车）`);
    },
    onStartMission: (missionId) => gameplay.startMission(missionId),
    onVehicleToggle: () => toggleVehicleDrive(),
    onToggleReplay: () => {
      gameplay.replay.active = !gameplay.replay.active;
      const el = $('replay-frame-readout');
      if (el) el.textContent = `${gameplay.replay.active ? '播放中' : '已暂停'} · 第 ${Math.floor(gameplay.replay.frame)} / ${gameplay.replay.totalFrames} 帧`;
      gtaHud?.showToast(gameplay.replay.active ? '5,143 帧航拍回放开始' : '航拍回放暂停');
    },
    onNextReplayShot: () => {
      const rep = gameplay.seekShot(gameplay.replay.shotIndex + 1);
      const el = $('replay-frame-readout');
      if (el) el.textContent = `机位 ${rep.shotIndex + 1}/21 · 第 ${Math.floor(rep.frame)} / ${rep.totalFrames} 帧`;
    },
    onToggleSplitScreen: (enabled) => {
      gameplay.replay.splitScreen = enabled;
      $('splitscreen-bar')?.classList.toggle('open', enabled);
      gtaHud?.showToast(enabled ? '已开启实景分屏对比线' : '已关闭分屏对比');
    },
    onToggleLayoutEditor: () => gameplay.toggleLayoutEditor(),
    onSetTimePreset: (t) => {
      $('time-select').value = t;
      env.setTimePreset(t);
      details.setTimePreset(t);
      env.updateForFocus(state.pos, state.mode === 'fly', true);
    },
    onFocalChange: (mm) => {
      const vfov = (2 * Math.atan(12 / Math.max(18, mm)) * 180) / Math.PI;
      camera.fov = THREE.MathUtils.clamp(vfov, 14, 82);
      camera.updateProjectionMatrix();
    },
    onCaptureCleanPhoto: () => {
      const wasHidden = state.hudHidden;
      setHudHidden(true);
      renderer.render(scene, camera);
      const link = document.createElement('a');
      link.download = `蓝光中学_Snapmatic_${state.currentSpawnId}.png`;
      link.href = canvas.toDataURL('image/png');
      link.click();
      setHudHidden(wasHidden);
    },
    onTimeScaleChange: (scale) => {
      state.timeScale = scale;
    },
    onCharacterSelected: (ch, idx) => {
      state.skySwitchTimer = 0.75;
      if (ch.id === 'aerial_drone') {
        setMode('fly');
      } else {
        setMode('walk');
        setPerspective('3p');
      }
      state.speedTier = Math.min(SPEED_TIERS.length - 1, idx % SPEED_TIERS.length);
      $('speed-btn').textContent = `速度：${SPEED_TIERS[state.speedTier].label}`;
    },
    onExitPointerLock: () => controls.exitLock(),
    getSaveSnapshot: () => ({
      spawn: state.currentSpawnId,
      perspective: state.perspective,
      mode: state.mode,
      cash: gameplay.cash,
      badges: [...gameplay.collectedBadges],
      x: Number(state.pos.x.toFixed(2)),
      y: Number(state.pos.y.toFixed(2)),
      z: Number(state.pos.z.toFixed(2)),
    }),
  });

  const spawnSelect = $('spawn-select');
  const quickPills = $('quick-spawns');
  for (const s of worldMeta.spawns) {
    spawnSelect.add(new Option(s.name, s.id));
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = 'pill';
    btn.textContent = s.name;
    btn.dataset.spawn = s.id;
    btn.addEventListener('click', () => {
      teleport(s.id);
      enterWalk();
    });
    quickPills.appendChild(btn);
  }

  function updateZoneUI(force = false) {
    const z = worldMeta.detectZone(state.pos.x, state.pos.z);
    if (!force && z.key === state.lastZoneKey) return;
    state.lastZoneKey = z.key;
    $('zone-name').textContent = z.name;
    $('zone-note').textContent = z.note;
    gtaHud.recordZone(z.key, z.name);
  }

  const camTarget = new THREE.Vector3();

  function syncCamera(bobOffset = 0) {
    if (state.perspective === '1p') {
      const eyeY = state.mode === 'fly' ? state.pos.y : state.pos.y + physics.eyeHeight + bobOffset;
      camera.position.set(state.pos.x, eyeY, state.pos.z);
      camera.rotation.set(state.pitch, state.yaw, 0, 'YXZ');
      return;
    }

    // Third-person collision-aware spring-arm camera orbiting behind the 蓝光中学 student avatar!
    const pivotY = state.mode === 'fly' ? state.pos.y : state.pos.y + 1.56;
    camTarget.set(state.pos.x, pivotY, state.pos.z);

    // Camera sits behind heading direction: backward vector in XZ = (sin(yaw), cos(yaw))
    const cosP = Math.cos(state.pitch);
    const dirX = Math.sin(state.yaw) * cosP;
    const dirY = -Math.sin(state.pitch);
    const dirZ = Math.cos(state.yaw) * cosP;

    const maxDist = state.tpDistance;
    const clearDist = state.mode === 'fly'
      ? maxDist
      : physics.cameraClearance(camTarget.x, camTarget.y, camTarget.z, dirX, dirY, dirZ, maxDist);

    const cx = camTarget.x + dirX * clearDist;
    const cz = camTarget.z + dirZ * clearDist;
    const minGroundY = physics.analyticGround(cx, cz) + 0.38;
    const skyLift = state.skySwitchTimer > 0 ? Math.sin((state.skySwitchTimer / 0.75) * Math.PI) * 28.0 : 0.0;
    const cy = Math.max(minGroundY, camTarget.y + dirY * clearDist) + skyLift;

    camera.position.set(cx, cy, cz);
    camera.lookAt(camTarget.x, camTarget.y + 0.08, camTarget.z);
  }

  function setPerspective(next) {
    if (next === state.perspective) return;
    state.perspective = next;
    const is3p = next === '3p';
    avatar.setVisible(is3p);
    $('crosshair').style.display = is3p ? 'none' : 'block';

    const btn = $('view-btn');
    if (btn) {
      btn.textContent = is3p ? '第三人称' : '第一人称';
      btn.classList.toggle('is-3p', is3p);
    }
    const touchView = $('touch-view');
    if (touchView) touchView.textContent = is3p ? '1P' : '3P';

    if (is3p) {
      state.charYaw = state.yaw;
      state.pitch = THREE.MathUtils.clamp(state.pitch, -0.78, 0.35);
      if (state.pitch > -0.05) state.pitch = -0.16;
      avatar.update(0.016, {
        pos: state.pos,
        targetYaw: state.charYaw,
        speed: 0,
        isSprinting: false,
        onGround: state.onGround,
        isFlyMode: state.mode === 'fly',
      });
    } else {
      state.pitch = THREE.MathUtils.clamp(state.pitch, -1.25, 1.25);
    }
    syncCamera(0);
  }

  function teleport(spawnId) {
    const s = worldMeta.spawns.find((item) => item.id === spawnId) || worldMeta.spawns[0];
    state.currentSpawnId = s.id;
    spawnSelect.value = s.id;
    state.pos.set(s.x, 0, s.z);
    const groundY = physics.sampleGround(s.x, s.z, 0.2);
    state.pos.y = state.mode === 'fly' ? Math.max(groundY + 26, 28) : groundY;
    state.velY = 0;
    state.onGround = state.mode === 'walk';
    state.yaw = s.yaw;
    state.charYaw = s.yaw;
    state.pitch = state.mode === 'fly'
      ? -0.35
      : state.perspective === '3p'
        ? -0.16
        : (s.pitch || 0.04);
    state.bobPhase = 0;
    avatar.update(0.016, {
      pos: state.pos,
      targetYaw: state.charYaw,
      speed: 0,
      isSprinting: false,
      onGround: state.onGround,
      isFlyMode: state.mode === 'fly',
    });
    syncCamera(0);
    env.updateForFocus(state.pos, state.mode === 'fly', true);
    realism.updateForest(state.pos, performance.now(), true);
    $('zone-name').textContent = s.name;
    $('zone-note').textContent = s.hint;
    state.lastZoneKey = s.group;
    minimap.draw(state.pos.x, state.pos.z, state.yaw);
    lastMapX = state.pos.x; lastMapZ = state.pos.z; lastMapYaw = state.yaw;
  }

  function setMode(nextMode) {
    if (nextMode === state.mode) return;
    state.mode = nextMode;
    if (nextMode === 'fly') {
      state.pos.y = Math.max(state.pos.y + 14, 16);
      state.velY = 0;
      state.onGround = false;
      state.pitch = Math.min(state.pitch, -0.22);
    } else {
      physics.resolveHorizontal(state.pos, 0, 0);
      state.pos.y = physics.sampleGround(state.pos.x, state.pos.z, 0.5);
      state.velY = 0;
      state.onGround = true;
      state.pitch = THREE.MathUtils.clamp(state.pitch, -0.55, 0.55);
    }
    const modeBtn = $('mode-btn');
    modeBtn.textContent = state.mode === 'fly' ? '自由飞行' : '地面行走';
    modeBtn.classList.toggle('is-fly', state.mode === 'fly');
    $('touch-fly').textContent = state.mode === 'fly' ? '落地' : '飞行';
    syncCamera(0);
    env.updateForFocus(state.pos, state.mode === 'fly', true);
    realism.updateForest(state.pos, performance.now(), true);
  }

  function cycleSpeed() {
    state.speedTier = (state.speedTier + 1) % SPEED_TIERS.length;
    $('speed-btn').textContent = `速度：${SPEED_TIERS[state.speedTier].label}`;
  }

  function setHudHidden(hidden) {
    state.hudHidden = hidden;
    document.body.classList.toggle('hud-hidden', hidden);
  }

  function enterWalk() {
    overlay.classList.add('hidden');
    controls.active = true;
    controls.requestLock();
  }

  function pauseWalk() {
    controls.active = false;
    controls.exitLock();
    overlay.classList.remove('hidden');
    enterBtn.textContent = '继续校园漫游';
  }

  const controls = new R2Controls(canvas, {
    onPause: () => {
      if (gtaHud.phoneOpen) {
        gtaHud.setPhoneOpen(false);
        return;
      }
      if (gtaHud.wheelKind) {
        gtaHud.closeWheel(false);
        return;
      }
      if (minimap.expanded) {
        minimap.setExpanded(false);
        return;
      }
      if (controls.active) pauseWalk();
    },
    onTogglePerspective: () => setPerspective(state.perspective === '1p' ? '3p' : '1p'),
    onToggleFly: () => setMode(state.mode === 'walk' ? 'fly' : 'walk'),
    onToggleHud: () => setHudHidden(!state.hudHidden),
    onToggleMap: () => minimap.setExpanded(!minimap.expanded),
    onZoomMinimap: () => {
      minimap.cycleZoom();
      minimap.draw(state.pos.x, state.pos.z, state.yaw, state.moveSpeed);
    },
    onTogglePhone: () => gtaHud.togglePhone(),
    onCharWheelStart: () => {
      if (controls.active) {
        controls.exitLock();
        gtaHud.openWheel('character');
      }
    },
    onCharWheelEnd: () => gtaHud.closeWheel(true),
    onRadioWheelStart: () => {
      if (controls.active) {
        controls.exitLock();
        gtaHud.openWheel('radio');
      }
    },
    onRadioWheelEnd: () => gtaHud.closeWheel(true),
    onVehicleToggle: () => {
      if (controls.active) toggleVehicleDrive();
    },
    onCycleMission: () => {
      if (controls.active) gameplay.startMission((gameplay.activeMissionId + 1) % CAMPUS_MISSIONS.length);
    },
    onDeviceChange: (dev) => gtaHud.setInputDevice(dev),
    onCycleSpeed: () => cycleSpeed(),
    onZoom: (dir) => {
      if (state.perspective === '3p') {
        state.tpDistance = THREE.MathUtils.clamp(state.tpDistance + dir * 0.45, 2.2, 8.5);
      }
    },
    onPointerLockChange: (locked) => {
      $('lock-tip').textContent = locked
        ? '鼠标已锁定 · C 切换1P/3P · Alt 角色轮盘 · I 手机 · Esc 暂停'
        : (controls.isCoarse ? '左摇杆移动 · 右屏拖动环顾' : '拖动或双击锁定视角 · C 切换1P/3P · Z 小地图缩放');
    },
  });

  enterBtn.addEventListener('click', enterWalk);
  $('enter-3p-btn')?.addEventListener('click', () => {
    setPerspective('3p');
    enterWalk();
  });
  spawnSelect.addEventListener('change', (e) => {
    teleport(e.target.value);
    canvas.focus?.({ preventScroll: true });
  });
  $('view-btn')?.addEventListener('click', () => setPerspective(state.perspective === '1p' ? '3p' : '1p'));
  $('touch-view')?.addEventListener('click', (e) => {
    e.stopPropagation();
    setPerspective(state.perspective === '1p' ? '3p' : '1p');
  });
  $('mode-btn').addEventListener('click', () => setMode(state.mode === 'walk' ? 'fly' : 'walk'));
  $('touch-fly').addEventListener('click', (e) => {
    e.stopPropagation();
    setMode(state.mode === 'walk' ? 'fly' : 'walk');
  });
  $('speed-btn').addEventListener('click', cycleSpeed);
  $('time-select').addEventListener('change', (e) => {
    env.setTimePreset(e.target.value);
    details.setTimePreset(e.target.value);
    env.updateForFocus(state.pos, state.mode === 'fly', true);
  });
  $('quality-select').addEventListener('change', (e) => {
    env.setQuality(e.target.value);
    currentDpr = env.baseDpr;
    realism.setQuality(e.target.value);
    realism.updateForest(state.pos, performance.now(), true);
    env.updateForFocus(state.pos, state.mode === 'fly', true);
  });

  const layersBtn = $('layers-btn');
  const layersMenu = $('layers-menu');
  layersBtn.addEventListener('click', (e) => {
    e.stopPropagation();
    layersMenu.classList.toggle('open');
  });
  document.addEventListener('click', (e) => {
    if (!layersMenu.contains(e.target) && e.target !== layersBtn) {
      layersMenu.classList.remove('open');
    }
  });

  const treeModeSelect = $('tree-mode-select');
  if (treeModeSelect) {
    treeModeSelect.value = state.treeMode;
    treeModeSelect.addEventListener('change', (e) => {
      state.treeMode = e.target.value;
      realism.setTreeMode(state.treeMode, state.pos);
    });
  }

  $('toggle-details')?.addEventListener('change', (e) => {
    state.showDetails = e.target.checked;
    details.group.visible = state.showDetails;
  });
  $('toggle-outside').addEventListener('change', (e) => {
    state.showOutside = e.target.checked;
    const x = root.getObjectByName('X');
    if (x) x.visible = state.showOutside;
  });
  $('toggle-bob').addEventListener('change', (e) => {
    state.bobEnabled = e.target.checked;
  });

  $('shot-btn').addEventListener('click', () => {
    renderer.render(scene, camera);
    const link = document.createElement('a');
    link.download = `蓝光中学_R2_${state.perspective}_${state.currentSpawnId}.png`;
    link.href = canvas.toDataURL('image/png');
    link.click();
  });

  $('fullscreen-btn').addEventListener('click', () => {
    if (!document.fullscreenElement) {
      document.documentElement.requestFullscreen?.().catch(() => {});
    } else {
      document.exitFullscreen?.().catch(() => {});
    }
  });

  $('pause-btn').addEventListener('click', pauseWalk);
  $('map-close').addEventListener('click', (e) => {
    e.stopPropagation();
    minimap.setExpanded(false);
  });

  canvas.addEventListener('dblclick', () => {
    if (controls.active && !controls.pointerLocked) controls.requestLock();
  });

  function handleResize() {
    const w = window.innerWidth;
    const h = window.innerHeight;
    camera.aspect = w / Math.max(1, h);
    camera.updateProjectionMatrix();
    renderer.setSize(w, h, false);
  }
  window.addEventListener('resize', handleResize);
  handleResize();

  let lastMapX = Infinity;
  let lastMapZ = Infinity;
  let lastMapYaw = Infinity;

  teleport('plaza');
  details.setTimePreset('morning');
  const gpuTip = gpuProfile.tier === 'dgpu'
    ? `独显加速就绪（${gpuProfile.shortName} · 自动开启独显高精画质）`
    : `当前图形设备：${gpuProfile.shortName}（建议用独显 Edge/Chrome 打开获取满帧高精体验）`;
  statusEl.textContent = `${gpuTip} · R2 全校 24 分区 · 第一/第三人称双视角`;
  enterBtn.disabled = false;
  enterBtn.textContent = '第一人称进入';
  const enter3p = $('enter-3p-btn');
  if (enter3p) enter3p.disabled = false;
  document.body.dataset.ready = '1';

  const forward = new THREE.Vector3();
  const right = new THREE.Vector3();
  let lastZoneCheck = 0;

  function stepSimulation(dt, overrideInput = null) {
    if (state.skySwitchTimer > 0) {
      state.skySwitchTimer = Math.max(0, state.skySwitchTimer - dt);
    }
    const safeDt = Math.min(0.05, Math.max(0.001, dt)) * state.timeScale;
    const look = overrideInput?.look ?? controls.consumeLook();
    if (gtaHud.wheelKind && (Math.abs(look.x) > 0.5 || Math.abs(look.y) > 0.5)) {
      gtaHud.updateWheelVector(look.x / 40, look.y / 40);
    }
    const keyTurn = overrideInput?.keyTurn ?? controls.keyTurnYaw;

    const sens = 0.0023;
    state.yaw -= look.x * sens;
    state.yaw += keyTurn * 1.65 * safeDt;
    const minPitch = state.perspective === '3p' ? -0.95 : -1.32;
    const maxPitch = state.perspective === '3p' ? 0.55 : 1.32;
    state.pitch = THREE.MathUtils.clamp(state.pitch - look.y * sens, minPitch, maxPitch);

    const move = overrideInput?.move ?? controls.moveVector;
    const sprint = overrideInput?.sprint ?? controls.isSprinting;
    const jump = overrideInput?.jump ?? controls.consumeJump();
    const flyVert = overrideInput?.flyVert ?? controls.flyVertical;

    const tier = SPEED_TIERS[state.speedTier];
    forward.set(-Math.sin(state.yaw), 0, -Math.cos(state.yaw));
    right.set(Math.cos(state.yaw), 0, -Math.sin(state.yaw));

    let bobOffset = 0;
    const moveMag = Math.hypot(move.x, move.z);
    let actualSpd = 0;

    const handbrake = controls.keys?.has('Space') || false;
    let vehTel = null;

    if (vehicles.activeVehicle) {
      vehTel = vehicles.tick(
        safeDt,
        { moveX: move.x, moveZ: move.z, sprint, handbrake },
        { playerPos: state.pos, infiniteNitro: gameplay.infiniteNitro }
      );
      const av = vehicles.activeVehicle;
      state.pos.copy(av.pos);
      state.charYaw = av.yaw;
      actualSpd = vehTel.speedMs;
      camera.fov = THREE.MathUtils.clamp(62 + actualSpd * 0.45, 62, 86);
      camera.updateProjectionMatrix();
    } else if (state.mode === 'fly') {
      const spd = tier.fly * (sprint ? 1.85 : 1.0);
      const dx = (forward.x * move.z + right.x * move.x) * spd * safeDt;
      const dz = (forward.z * move.z + right.z * move.x) * spd * safeDt;
      const dy = flyVert * spd * 0.65 * safeDt;
      state.pos.x = THREE.MathUtils.clamp(state.pos.x + dx, -380, 380);
      state.pos.z = THREE.MathUtils.clamp(state.pos.z + dz, -320, 320);
      const minY = physics.analyticGround(state.pos.x, state.pos.z) + 2.2;
      state.pos.y = THREE.MathUtils.clamp(state.pos.y + dy, minY, 260);
      actualSpd = moveMag * spd;
      if (moveMag > 0.08) {
        state.charYaw = Math.atan2(-(forward.x * move.z + right.x * move.x), -(forward.z * move.z + right.z * move.x));
      }
      vehTel = vehicles.tick(safeDt, {}, { playerPos: state.pos, infiniteNitro: gameplay.infiniteNitro });
    } else {
      const spd = sprint ? tier.sprint : tier.walk;
      const vx = forward.x * move.z + right.x * move.x;
      const vz = forward.z * move.z + right.z * move.x;
      const dx = vx * spd * safeDt;
      const dz = vz * spd * safeDt;

      if (Math.hypot(dx, dz) > 1e-5) {
        const oldX = state.pos.x;
        const oldZ = state.pos.z;
        physics.resolveHorizontal(state.pos, dx, dz);
        actualSpd = Math.hypot(state.pos.x - oldX, state.pos.z - oldZ) / safeDt;
        state.charYaw = Math.atan2(-vx, -vz);
      }

      const groundY = physics.sampleGround(state.pos.x, state.pos.z, state.pos.y);

      if (jump && state.onGround) {
        state.velY = 5.4;
        state.onGround = false;
      }

      if (!state.onGround) {
        state.velY -= 14.5 * safeDt;
        state.pos.y += state.velY * safeDt;
        if (state.pos.y <= groundY) {
          state.pos.y = groundY;
          state.velY = 0;
          state.onGround = true;
        }
      } else {
        const diff = groundY - state.pos.y;
        if (Math.abs(diff) < 0.015) {
          state.pos.y = groundY;
        } else if (diff > 0 && diff <= physics.maxStepHeight + 0.05) {
          state.pos.y += diff * Math.min(1, safeDt * 18);
        } else if (diff < 0 && diff > -0.5) {
          state.pos.y += diff * Math.min(1, safeDt * 16);
        } else if (diff < -0.5) {
          state.onGround = false;
        }
      }

      if (state.perspective === '1p' && state.bobEnabled && state.onGround && moveMag > 0.08) {
        state.bobPhase += safeDt * (sprint ? 11.2 : 7.6) * moveMag;
        bobOffset = Math.sin(state.bobPhase) * (sprint ? 0.055 : 0.032);
      }
      vehTel = vehicles.tick(safeDt, {}, { playerPos: state.pos, infiniteNitro: gameplay.infiniteNitro });
    }

    state.moveSpeed = actualSpd;
    avatar.update(safeDt, {
      pos: state.pos,
      targetYaw: state.charYaw,
      speed: actualSpd,
      isSprinting: sprint,
      onGround: state.onGround,
      isFlyMode: state.mode === 'fly',
    });

    if (vehTel) {
      minimap.setPoliceCones(vehTel.conesPx);
      if (vehTel.speedMs > 18 && vehTel.policeLoS) {
        wantedHeat = Math.min(5, wantedHeat + safeDt * 0.7);
      } else if (!vehTel.policeLoS && wantedHeat > 0) {
        wantedHeat = Math.max(0, wantedHeat - safeDt * 0.25);
      }
      wantedStars = Math.ceil(wantedHeat);
      gtaHud.renderProgression(gameplay.cash, gameplay.collectedBadges.size, wantedStars, vehTel.policeLoS);
    }

    gameplay.tick(safeDt, state.pos, vehTel, gtaHud);

    syncCamera(bobOffset);
    env.updateForFocus(state.pos, state.mode === 'fly');
    realism.updateForest(state.pos);

    const hdg = headingLabel(state.yaw);
    $('compass-dir').textContent = hdg.label;
    $('compass-deg').textContent = `${String(hdg.deg).padStart(3, '0')}°`;
    $('altitude-tag').textContent = state.mode === 'fly'
      ? `高度 ${state.pos.y.toFixed(1)}m`
      : vehicles.activeVehicle
        ? `${vehicles.activeVehicle.spec.name} · ${(actualSpd * 3.6).toFixed(0)} km/h`
        : `海拔 ${state.pos.y.toFixed(2)}m`;

    if (
      Math.hypot(state.pos.x - lastMapX, state.pos.z - lastMapZ) > 0.35 ||
      Math.abs(state.yaw - lastMapYaw) > 0.035 ||
      (vehTel && vehTel.conesPx.length > 0)
    ) {
      lastMapX = state.pos.x;
      lastMapZ = state.pos.z;
      lastMapYaw = state.yaw;
      minimap.draw(state.pos.x, state.pos.z, state.yaw, actualSpd);
    }

    gtaHud.tick(safeDt, minimap.getGpsInfo(state.pos.x, state.pos.z), moveMag > 0.05 || !!vehicles.activeVehicle);

    const now = performance.now();
    if (now - lastZoneCheck > 320) {
      lastZoneCheck = now;
      updateZoneUI();
    }
  }

  let prevTime = performance.now();
  let fpsFrames = 0;
  let fpsLast = prevTime;
  let currentDpr = env.baseDpr;
  const fpsEl = $('fps-tag');

  function animate(now) {
    requestAnimationFrame(animate);
    const dt = (now - prevTime) / 1000;
    prevTime = now;
    controls.pollGamepad(Math.min(0.05, dt));
    if (controls.active) {
      stepSimulation(dt);
    } else if (state.perspective === '3p') {
      avatar.update(Math.min(0.05, dt), {
        pos: state.pos,
        targetYaw: state.charYaw,
        speed: 0,
        isSprinting: false,
        onGround: state.onGround,
        isFlyMode: state.mode === 'fly',
      });
    }
    if (state.showDetails) {
      details.updateAnimation(now * 0.001);
    }
    renderer.render(scene, camera);

    fpsFrames++;
    if (now - fpsLast >= 750) {
      const fps = Math.round((fpsFrames * 1000) / (now - fpsLast));
      if (fpsEl) {
        fpsEl.textContent = `${fps} FPS`;
        fpsEl.style.color = fps >= 40 ? '#8ee6a8' : fps >= 22 ? '#f6d57a' : '#ff9885';
      }
      if (env.quality !== 'ultra' && env.quality !== 'high' && fps < 22 && currentDpr > 0.68) {
        currentDpr = Math.max(0.68, Number((currentDpr - 0.12).toFixed(2)));
        renderer.setPixelRatio(currentDpr);
        handleResize();
      } else if (fps >= 50 && currentDpr < env.baseDpr) {
        currentDpr = Math.min(env.baseDpr, Number((currentDpr + 0.08).toFixed(2)));
        renderer.setPixelRatio(currentDpr);
        handleResize();
      }
      fpsFrames = 0;
      fpsLast = now;
    }
  }
  requestAnimationFrame(animate);

  window.__R2_FP__ = {
    enter: () => enterWalk(),
    pause: () => pauseWalk(),
    teleport: (id) => { teleport(id); renderer.render(scene, camera); },
    setMode: (m) => { setMode(m); renderer.render(scene, camera); },
    setPerspective: (p) => { setPerspective(p); renderer.render(scene, camera); },
    setTimePreset: (t) => {
      $('time-select').value = t;
      env.setTimePreset(t);
      details.setTimePreset(t);
      env.updateForFocus(state.pos, state.mode === 'fly', true);
      renderer.render(scene, camera);
    },
    setQuality: (q) => {
      $('quality-select').value = q;
      env.setQuality(q);
      currentDpr = env.baseDpr;
      realism.setQuality(q);
      realism.updateForest(state.pos, performance.now(), true);
      env.updateForFocus(state.pos, state.mode === 'fly', true);
      renderer.render(scene, camera);
    },
    getState: () => ({
      mode: state.mode,
      perspective: state.perspective,
      gpu: gpuProfile,
      x: Number(state.pos.x.toFixed(3)),
      y: Number(state.pos.y.toFixed(3)),
      z: Number(state.pos.z.toFixed(3)),
      yaw: Number(state.yaw.toFixed(3)),
      pitch: Number(state.pitch.toFixed(3)),
      onGround: state.onGround,
      zone: $('zone-name').textContent,
      spawn: state.currentSpawnId,
      spawnsCount: worldMeta.spawns.length,
      hasRealTrees: realism.hasRealTrees,
      cash: gameplay.cash,
      badges: gameplay.collectedBadges.size,
      wantedStars,
      activeVehicle: vehicles.activeVehicle ? vehicles.activeVehicle.spec.id : null,
      activeMission: gameplay.activeMissionId,
      aerialFrame: Math.floor(gameplay.replay.frame),
      drawCalls: renderer.info.render.calls,
      triangles: renderer.info.render.triangles,
    }),
  };
}

boot().catch((err) => {
  console.error(err);
  const el = $('load-status');
  if (el) el.textContent = `启动失败：${err.message || err}`;
});
