// Full 1:1 GTA V-inspired HUD controller for WebGL Campus Roaming:
// - Bottom-left 3-bar vitals (Health, Armor, Special), GPS ETA, & input device badge
// - Top-right wanted stars (LoS / grey cooldown) & zone progress
// - Hold-to-open radial Character Wheel (Alt / G) & Campus FM Radio Wheel (X)
// - Multi-app interactive iFruit Campus Smartphone (I / F1 / button)
// - 5s auto-fade immersion & localStorage persistence

export const CAMPUS_CHARACTERS = [
  { id: 'winter_girl', name: '冬装少女', tag: 'LGZX 冬装', color: '#4ade80', speedMult: 1.0, ability: '校园快跑' },
  { id: 'jk_sailor', name: '水手服', tag: 'JK 校服', color: '#38bdf8', speedMult: 1.05, ability: '轻盈跳跃' },
  { id: 'winter_boy', name: '冬装男生', tag: 'LGZX 运动', color: '#facc15', speedMult: 1.08, ability: '耐力持久' },
  { id: 'aerial_drone', name: '航拍巡游', tag: '自由飞行', color: '#c084fc', speedMult: 1.25, ability: '高空视角' },
];

export const CAMPUS_RADIO_STATIONS = [
  { id: 0, name: '关掉电台', freq: 'OFF', mood: '原声校园环境音' },
  { id: 1, name: '蓝光晨读 FM', freq: '96.4', mood: '清晨钢琴与微风' },
  { id: 2, name: '操场节拍', freq: '101.8', mood: '动感合成器节拍' },
  { id: 3, name: '晚自习轻音', freq: '105.2', mood: '静谧 Lo-Fi 氛围' },
];

const SAVE_KEY = 'languang_r2_gtav_save_v1';

export class R2GtaVHud {
  constructor(hooks) {
    this.hooks = hooks;
    this.activeChar = 0;
    this.activeRadio = 0;
    this.wheelKind = null; // null | 'character' | 'radio'
    this.wheelHighlight = 0;
    this.phoneOpen = false;
    this.phoneApp = 'home';
    this.hudScale = 1.0;
    this.autoFadeEnabled = true;
    this.idleTimer = 0;
    this.discoveredZones = new Set();
    this.cameraFocalMm = 38;
    this.vitals = { health: 100, armor: 50, special: 100 };
    this.wantedStars = 0;
    this.audioCtx = null;
    this.radioNode = null;

    this._loadSavedMeta();
    this._bindDom();
    this.renderVitals();
    this.renderBadges();
  }

  _loadSavedMeta() {
    try {
      const raw = localStorage.getItem(SAVE_KEY);
      if (!raw) return;
      const data = JSON.parse(raw);
      if (Array.isArray(data.discoveredZones)) {
        this.discoveredZones = new Set(data.discoveredZones);
      }
      if (typeof data.hudScale === 'number') {
        this.hudScale = Math.max(0.75, Math.min(1.35, data.hudScale));
      }
      if (typeof data.activeChar === 'number') {
        this.activeChar = Math.max(0, Math.min(3, data.activeChar));
      }
    } catch {}
  }

  _bindDom() {
    const $ = (id) => document.getElementById(id);
    this.elPhone = $('ifruit-phone');
    this.elWheel = $('radial-wheel');
    this.elWheelTitle = $('radial-title');
    this.elWheelItems = $('radial-items');
    this.elWheelCenter = $('radial-center');
    this.elGpsLine = $('gps-readout');
    this.elInputBadge = $('input-device-badge');
    this.elToast = $('gta-toast');

    $('phone-toggle-btn')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.togglePhone();
    });
    $('touch-phone')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.togglePhone();
    });
    $('touch-wheel')?.addEventListener('click', (e) => {
      e.stopPropagation();
      if (this.wheelKind) this.closeWheel(true);
      else this.openWheel('character');
    });
    $('phone-close-btn')?.addEventListener('click', () => this.setPhoneOpen(false));
    $('phone-back-btn')?.addEventListener('click', () => this.openPhoneApp('home'));

    // Phone home grid
    document.querySelectorAll('[data-phone-app]').forEach((btn) => {
      btn.addEventListener('click', () => this.openPhoneApp(btn.dataset.phoneApp));
    });

    // Radial wheel mouse hover/click fallback
    this.elWheel?.addEventListener('pointermove', (e) => {
      if (!this.wheelKind) return;
      const rect = this.elWheel.getBoundingClientRect();
      const dx = (e.clientX - (rect.left + rect.width * 0.5)) / (rect.width * 0.5);
      const dy = (e.clientY - (rect.top + rect.height * 0.5)) / (rect.height * 0.5);
      this.updateWheelVector(dx, dy);
    });
    this.elWheel?.addEventListener('click', () => {
      if (this.wheelKind) this.closeWheel(true);
    });

    // Snapmatic focal slider
    const focalSlider = $('snap-focal-slider');
    focalSlider?.addEventListener('input', (e) => {
      this.cameraFocalMm = Number(e.target.value);
      const label = $('snap-focal-val');
      if (label) label.textContent = `${this.cameraFocalMm}mm`;
      this.hooks.onFocalChange?.(this.cameraFocalMm);
    });
    $('snap-capture-btn')?.addEventListener('click', () => this.hooks.onCaptureCleanPhoto?.());

    // HUD Scale & Adaptation
    const scaleSlider = $('hud-scale-slider');
    if (scaleSlider) {
      scaleSlider.value = String(this.hudScale);
      document.documentElement.style.setProperty('--hud-scale', String(this.hudScale));
      scaleSlider.addEventListener('input', (e) => {
        this.hudScale = Number(e.target.value);
        document.documentElement.style.setProperty('--hud-scale', String(this.hudScale));
      });
    }
    $('toggle-autofade')?.addEventListener('change', (e) => {
      this.autoFadeEnabled = e.target.checked;
      if (!this.autoFadeEnabled) document.body.classList.remove('hud-idle');
    });
    $('phone-quicksave-btn')?.addEventListener('click', () => {
      this.saveGameState();
      this.showToast('已完成快速存档（位置、角色、校徽打卡）');
    });

    // Populate GPS spawn list inside phone
    const gpsList = $('phone-gps-list');
    if (gpsList && this.hooks.getSpawns) {
      for (const s of this.hooks.getSpawns()) {
        const row = document.createElement('div');
        row.className = 'phone-list-row';
        const name = document.createElement('span');
        name.textContent = s.name;
        const btnNav = document.createElement('button');
        btnNav.type = 'button';
        btnNav.textContent = '导航';
        btnNav.addEventListener('click', () => {
          this.hooks.onSetWaypoint?.(s.id);
          this.showToast(`GPS 已锁定：${s.name}`);
        });
        const btnTp = document.createElement('button');
        btnTp.type = 'button';
        btnTp.textContent = '直达';
        btnTp.addEventListener('click', () => {
          this.hooks.onTeleport?.(s.id);
          this.setPhoneOpen(false);
        });
        row.append(name, btnNav, btnTp);
        gpsList.appendChild(row);
      }
    }

    // Populate time presets inside phone
    document.querySelectorAll('[data-phone-time]').forEach((btn) => {
      btn.addEventListener('click', () => {
        this.hooks.onSetTimePreset?.(btn.dataset.phoneTime);
        this.showToast(`已切换光照：${btn.textContent}`);
      });
    });

    // Populate character quick cards inside phone
    const charList = $('phone-char-list');
    if (charList) {
      CAMPUS_CHARACTERS.forEach((ch, idx) => {
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'phone-action-btn';
        btn.textContent = `${ch.name} · ${ch.tag}`;
        btn.addEventListener('click', () => {
          this.commitCharacter(idx);
          this.setPhoneOpen(false);
        });
        charList.appendChild(btn);
      });
    }

    // Populate Garage (8 Vehicles) inside phone
    const garageList = $('phone-garage-list');
    if (garageList && this.hooks.getVehicles) {
      for (const v of this.hooks.getVehicles()) {
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'phone-action-btn';
        btn.textContent = `🚗 空投召唤：${v.name} (极速 ${v.maxSpd}m/s)`;
        btn.addEventListener('click', () => {
          this.hooks.onAirdropVehicle?.(v.id);
          this.setPhoneOpen(false);
        });
        garageList.appendChild(btn);
      }
    }

    // Populate 8 Campus Missions inside phone
    const missionList = $('phone-mission-list');
    if (missionList && this.hooks.getMissions) {
      for (const m of this.hooks.getMissions()) {
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'phone-action-btn';
        btn.textContent = m.reward > 0 ? `🎯 ${m.name} (+¥${m.reward})` : `🕊️ ${m.name}`;
        btn.addEventListener('click', () => {
          this.hooks.onStartMission?.(m.id);
          this.setPhoneOpen(false);
        });
        missionList.appendChild(btn);
      }
    }

    // Aerial 5,143-frame Replay & Splitscreen + HUD Layout Editor
    $('replay-toggle-btn')?.addEventListener('click', () => this.hooks.onToggleReplay?.());
    $('replay-next-shot-btn')?.addEventListener('click', () => this.hooks.onNextReplayShot?.());
    $('toggle-splitscreen')?.addEventListener('change', (e) => this.hooks.onToggleSplitScreen?.(e.target.checked));
    $('layout-edit-btn')?.addEventListener('click', () => {
      this.hooks.onToggleLayoutEditor?.();
      this.setPhoneOpen(false);
    });
    $('touch-vehicle')?.addEventListener('click', (e) => {
      e.stopPropagation();
      this.hooks.onVehicleToggle?.();
    });

    // Populate radio list inside phone
    const radioList = $('phone-radio-list');
    if (radioList) {
      CAMPUS_RADIO_STATIONS.forEach((st, idx) => {
        const btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'phone-action-btn';
        btn.textContent = `${st.freq} · ${st.name}（${st.mood}）`;
        btn.addEventListener('click', () => this.commitRadio(idx));
        radioList.appendChild(btn);
      });
    }
  }

  notifyActivity() {
    this.idleTimer = 0;
    document.body.classList.remove('hud-idle');
  }

  setInputDevice(device) {
    if (!this.elInputBadge) return;
    const labels = {
      kbd: '键鼠 [Alt]轮盘 [F]驾车 [Z]地图 [I]手机',
      gamepad: '手柄 [Y]视角 [十字键]手机/轮盘',
      touch: '触屏 左摇杆/右滑视角',
    };
    this.elInputBadge.textContent = labels[device] || labels.kbd;
  }

  recordZone(zoneKey, zoneName) {
    if (!zoneKey || this.discoveredZones.has(zoneKey)) return;
    this.discoveredZones.add(zoneKey);
    this.renderBadges();
    this.showToast(`发现校园地标：${zoneName}（${this.discoveredZones.size}/12）`);
  }

  renderProgression(cash, goldenBadgeCount, wantedStars = 0, policeLoS = false) {
    this.wantedStars = wantedStars;
    const cashEl = document.getElementById('phone-cash-summary');
    if (cashEl) {
      cashEl.textContent = `校园资金：¥${cash} · 黄金校徽：${goldenBadgeCount}/20 · 通缉星级：${'★'.repeat(wantedStars)}${'☆'.repeat(Math.max(0, 5 - wantedStars))}`;
    }
    const topBadge = document.getElementById('gta-badge-count');
    if (topBadge) {
      const starStr = wantedStars > 0 ? ` · ${policeLoS ? '🔴🔵' : '⚪'}${'★'.repeat(wantedStars)}` : '';
      topBadge.textContent = `校徽 ${goldenBadgeCount}/20 · ¥${cash}${starStr}`;
    }
  }

  renderBadges() {
    const el = document.getElementById('phone-badges-summary');
    if (el) {
      const list = [...this.discoveredZones].join(' · ') || '尚未打卡，在校园内走动即可自动发现';
      el.textContent = `已探索区域 (${this.discoveredZones.size}/12)：${list}`;
    }
    const topBadge = document.getElementById('gta-badge-count');
    if (topBadge) topBadge.textContent = `地标 ${this.discoveredZones.size}/12`;
  }

  renderVitals() {
    const setW = (id, pct) => {
      const el = document.getElementById(id);
      if (el) el.style.width = `${Math.max(0, Math.min(100, pct))}%`;
    };
    setW('vital-health', this.vitals.health);
    setW('vital-armor', this.vitals.armor);
    setW('vital-special', this.vitals.special);
  }

  setPhoneOpen(open) {
    this.phoneOpen = open;
    this.notifyActivity();
    if (this.elPhone) {
      this.elPhone.classList.toggle('open', open);
      this.elPhone.setAttribute('aria-hidden', open ? 'false' : 'true');
      if (open) {
        this.hooks.onExitPointerLock?.();
      }
    }
  }

  togglePhone() {
    this.setPhoneOpen(!this.phoneOpen);
    if (this.phoneOpen) this.openPhoneApp('home');
  }

  openPhoneApp(appId) {
    this.phoneApp = appId;
    document.querySelectorAll('.phone-screen').forEach((el) => {
      el.classList.toggle('active', el.dataset.screen === appId);
    });
    const backBtn = document.getElementById('phone-back-btn');
    if (backBtn) backBtn.style.visibility = appId === 'home' ? 'hidden' : 'visible';
    const title = document.getElementById('phone-app-title');
    const names = {
      home: 'iFruit · 蓝光校园',
      gps: '校园 GPS 导航',
      chars: '角色切换',
      garage: '载具车库 (8款)',
      missions: '校园任务 (8项)',
      weather: '时段与天气',
      camera: '快拍相机',
      radio: '校园 FM 电台',
      badges: '校徽与地标',
      replay: '5143帧 航拍回放',
      settings: '适配与布局',
    };
    if (title) title.textContent = names[appId] || names.home;
  }

  openWheel(kind) {
    this.wheelKind = kind;
    this.wheelHighlight = kind === 'character' ? this.activeChar : this.activeRadio;
    this.notifyActivity();
    this.hooks.onTimeScaleChange?.(0.25);
    this._renderWheel();
    this.elWheel?.classList.add('open');
  }

  updateWheelVector(dx, dy) {
    if (!this.wheelKind) return;
    const mag = Math.hypot(dx, dy);
    if (mag < 0.22) return;
    let angle = Math.atan2(dx, -dy);
    if (angle < 0) angle += Math.PI * 2;
    const count = 4;
    const sector = Math.floor((angle + (Math.PI * 2) / (count * 2)) / ((Math.PI * 2) / count)) % count;
    if (sector !== this.wheelHighlight) {
      this.wheelHighlight = sector;
      this._renderWheel();
    }
  }

  closeWheel(commit = true) {
    if (!this.wheelKind) return;
    const kind = this.wheelKind;
    const selected = this.wheelHighlight;
    this.wheelKind = null;
    this.elWheel?.classList.remove('open');
    this.hooks.onTimeScaleChange?.(1.0);
    if (!commit) return;
    if (kind === 'character') this.commitCharacter(selected);
    else if (kind === 'radio') this.commitRadio(selected);
  }

  _renderWheel() {
    if (!this.elWheelItems) return;
    const list = this.wheelKind === 'character' ? CAMPUS_CHARACTERS : CAMPUS_RADIO_STATIONS;
    if (this.elWheelTitle) {
      this.elWheelTitle.textContent = this.wheelKind === 'character' ? '角色切换轮盘' : '校园电台轮盘';
    }
    this.elWheelItems.innerHTML = '';
    list.forEach((item, idx) => {
      const btn = document.createElement('button');
      btn.type = 'button';
      btn.className = `wheel-sector s-${idx}${idx === this.wheelHighlight ? ' active' : ''}`;
      btn.textContent = item.name;
      btn.addEventListener('click', (e) => {
        e.stopPropagation();
        this.wheelHighlight = idx;
        this.closeWheel(true);
      });
      this.elWheelItems.appendChild(btn);
    });
    const cur = list[this.wheelHighlight];
    if (this.elWheelCenter && cur) {
      this.elWheelCenter.textContent = this.wheelKind === 'character' ? `${cur.tag} · ${cur.ability}` : `${cur.freq} ${cur.mood}`;
    }
  }

  commitCharacter(idx) {
    this.activeChar = idx;
    const ch = CAMPUS_CHARACTERS[idx] || CAMPUS_CHARACTERS[0];
    this.hooks.onCharacterSelected?.(ch, idx);
    this.showToast(`已切换角色：${ch.name}（${ch.ability}）`);
  }

  commitRadio(idx) {
    this.activeRadio = idx;
    const st = CAMPUS_RADIO_STATIONS[idx] || CAMPUS_RADIO_STATIONS[0];
    this._playStationChime(idx);
    this.showToast(`电台：${st.name} (${st.freq})`);
  }

  _playStationChime(idx) {
    if (idx === 0) return;
    try {
      const Ctx = window.AudioContext || window.webkitAudioContext;
      if (!Ctx) return;
      if (!this.audioCtx) this.audioCtx = new Ctx();
      const osc = this.audioCtx.createOscillator();
      const gain = this.audioCtx.createGain();
      osc.type = 'triangle';
      osc.frequency.value = [0, 523.25, 659.25, 440][idx] || 523.25;
      gain.gain.setValueAtTime(0.05, this.audioCtx.currentTime);
      gain.gain.exponentialRampToValueAtTime(0.001, this.audioCtx.currentTime + 0.28);
      osc.connect(gain).connect(this.audioCtx.destination);
      osc.start();
      osc.stop(this.audioCtx.currentTime + 0.29);
    } catch {}
  }

  showToast(msg) {
    if (!this.elToast) return;
    this.elToast.textContent = msg;
    this.elToast.classList.add('show');
    clearTimeout(this._toastTimer);
    this._toastTimer = setTimeout(() => this.elToast?.classList.remove('show'), 2600);
  }

  saveGameState() {
    try {
      const snap = this.hooks.getSaveSnapshot?.() || {};
      localStorage.setItem(SAVE_KEY, JSON.stringify({
        ...snap,
        activeChar: this.activeChar,
        hudScale: this.hudScale,
        discoveredZones: [...this.discoveredZones],
        savedAt: Date.now(),
      }));
    } catch {}
  }

  tick(dt, gpsInfo, isMoving) {
    if (this.elGpsLine) {
      this.elGpsLine.textContent = gpsInfo
        ? `GPS → ${gpsInfo.label} · ${gpsInfo.distMeters.toFixed(0)}m`
        : 'GPS 未设定（按 I 打开手机设定路线）';
    }
    if (isMoving || this.phoneOpen || this.wheelKind) {
      this.notifyActivity();
    } else if (this.autoFadeEnabled) {
      this.idleTimer += dt;
      if (this.idleTimer > 5.0) {
        document.body.classList.add('hud-idle');
      }
    }
  }
}
