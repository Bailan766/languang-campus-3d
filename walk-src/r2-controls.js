// Unified desktop (PointerLock + drag fallback + WASD/Arrows), Gamepad API, and mobile (joystick + look pad) controls.

export class R2Controls {
  constructor(canvas, callbacks = {}) {
    this.canvas = canvas;
    this.callbacks = callbacks;
    this.keys = new Set();
    this.moveStick = { x: 0, z: 0 };
    this.lookDelta = { x: 0, y: 0 };
    this.gpMove = { x: 0, z: 0 };
    this.gpLook = { x: 0, y: 0 };
    this.gpSprint = false;
    this.jumpQueued = false;
    this.touchSprint = false;
    this.active = false;
    this.pointerLocked = false;
    this.isCoarse = window.matchMedia('(pointer: coarse)').matches;
    this.deviceMode = this.isCoarse ? 'touch' : 'kbd';
    this._prevGpButtons = [];
    this._cleanup = [];

    this._bindEvents();
  }

  _setDevice(mode) {
    if (this.deviceMode === mode) return;
    this.deviceMode = mode;
    this.callbacks.onDeviceChange?.(mode);
  }

  _on(target, type, handler, opts) {
    target.addEventListener(type, handler, opts);
    this._cleanup.push(() => target.removeEventListener(type, handler, opts));
  }

  _bindEvents() {
    const { canvas } = this;

    this._on(document, 'pointerlockchange', () => {
      const locked = document.pointerLockElement === canvas;
      this.pointerLocked = locked;
      this.callbacks.onPointerLockChange?.(locked);
    });

    this._on(document, 'keydown', (e) => {
      const tag = e.target?.tagName;
      if (tag === 'INPUT' || tag === 'SELECT' || tag === 'TEXTAREA') return;
      this._setDevice('kbd');

      if (e.code === 'Escape') {
        this.clearInputs();
        this.callbacks.onPause?.();
        return;
      }
      if (e.code === 'KeyC' && !e.repeat) {
        this.callbacks.onTogglePerspective?.();
        return;
      }
      if (e.code === 'KeyV' && !e.repeat) {
        this.callbacks.onToggleFly?.();
        return;
      }
      if (e.code === 'KeyH' && !e.repeat) {
        this.callbacks.onToggleHud?.();
        return;
      }
      if (e.code === 'KeyM' && !e.repeat) {
        this.callbacks.onToggleMap?.();
        return;
      }
      if (e.code === 'KeyZ' && !e.repeat) {
        this.callbacks.onZoomMinimap?.();
        return;
      }
      if ((e.code === 'KeyI' || e.code === 'F1') && !e.repeat) {
        e.preventDefault();
        this.callbacks.onTogglePhone?.();
        return;
      }
      if ((e.code === 'AltLeft' || e.code === 'KeyG') && !e.repeat) {
        e.preventDefault();
        this.callbacks.onCharWheelStart?.();
        return;
      }
      if (e.code === 'KeyR' && !e.repeat) {
        this.callbacks.onRadioWheelStart?.();
        return;
      }
      if (e.code === 'KeyX' && !e.repeat) {
        this.callbacks.onRadioWheelStart?.();
        return;
      }
      if (e.code === 'KeyF' && !e.repeat) {
        this.callbacks.onVehicleToggle?.();
        return;
      }
      if (e.code === 'KeyJ' && !e.repeat) {
        this.callbacks.onCycleMission?.();
        return;
      }
      if (e.code === 'Tab') {
        e.preventDefault();
        if (!e.repeat) this.callbacks.onCycleSpeed?.();
        return;
      }

      if (!this.active) return;

      const handled = [
        'KeyW', 'KeyA', 'KeyS', 'KeyD',
        'ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight',
        'ShiftLeft', 'ShiftRight', 'Space',
        'ControlLeft', 'ControlRight', 'KeyQ', 'KeyE',
      ];
      if (handled.includes(e.code)) {
        e.preventDefault();
        this.keys.add(e.code);
        if (e.code === 'Space' && !e.repeat) {
          this.jumpQueued = true;
        }
      }
    });

    this._on(document, 'keyup', (e) => {
      this.keys.delete(e.code);
      if (e.code === 'AltLeft' || e.code === 'KeyG') {
        this.callbacks.onCharWheelEnd?.();
      }
      if (e.code === 'KeyR' || e.code === 'KeyX') {
        this.callbacks.onRadioWheelEnd?.();
      }
    });

    this._on(window, 'blur', () => {
      this.clearInputs();
    });

    this._on(document, 'visibilitychange', () => {
      if (document.hidden) this.clearInputs();
    });

    this._on(document, 'mousemove', (e) => {
      if (!this.active || !this.pointerLocked) return;
      this._setDevice('kbd');
      this.lookDelta.x += e.movementX;
      this.lookDelta.y += e.movementY;
    });

    let dragId = null;
    let lastX = 0;
    let lastY = 0;

    this._on(canvas, 'pointerdown', (e) => {
      if (!this.active) return;
      if (e.button !== 0 && e.pointerType === 'mouse') return;
      this._setDevice(e.pointerType === 'touch' ? 'touch' : 'kbd');
      canvas.focus?.({ preventScroll: true });
      dragId = e.pointerId;
      lastX = e.clientX;
      lastY = e.clientY;
      try { canvas.setPointerCapture(e.pointerId); } catch {}
    });

    this._on(canvas, 'pointermove', (e) => {
      if (!this.active || this.pointerLocked || dragId !== e.pointerId) return;
      const mult = e.pointerType === 'touch' ? 1.35 : 1.05;
      this.lookDelta.x += (e.clientX - lastX) * mult;
      this.lookDelta.y += (e.clientY - lastY) * mult;
      lastX = e.clientX;
      lastY = e.clientY;
    });

    const endDrag = (e) => {
      if (dragId === e.pointerId) dragId = null;
    };
    this._on(canvas, 'pointerup', endDrag);
    this._on(canvas, 'pointercancel', endDrag);

    this._on(canvas, 'wheel', (e) => {
      if (!this.active) return;
      e.preventDefault();
      this.callbacks.onZoom?.(Math.sign(e.deltaY));
    }, { passive: false });

    const stick = document.getElementById('joystick');
    if (stick) {
      let sid = null;
      let cx = 0;
      let cy = 0;
      const maxR = 38;

      const updateStick = (e) => {
        if (e.pointerId !== sid) return;
        let dx = e.clientX - cx;
        let dy = e.clientY - cy;
        const len = Math.hypot(dx, dy);
        if (len > maxR) {
          dx *= maxR / len;
          dy *= maxR / len;
        }
        this.moveStick.x = dx / maxR;
        this.moveStick.z = -dy / maxR;
        this.touchSprint = len > maxR * 0.88;
        stick.style.setProperty('--jx', `${dx.toFixed(1)}px`);
        stick.style.setProperty('--jy', `${dy.toFixed(1)}px`);
      };

      this._on(stick, 'pointerdown', (e) => {
        e.stopPropagation();
        this._setDevice('touch');
        sid = e.pointerId;
        const r = stick.getBoundingClientRect();
        cx = r.left + r.width / 2;
        cy = r.top + r.height / 2;
        try { stick.setPointerCapture(sid); } catch {}
        updateStick(e);
      });
      this._on(stick, 'pointermove', updateStick);
      const resetStick = (e) => {
        if (e.pointerId !== sid) return;
        sid = null;
        this.moveStick.x = 0;
        this.moveStick.z = 0;
        this.touchSprint = false;
        stick.style.setProperty('--jx', '0px');
        stick.style.setProperty('--jy', '0px');
      };
      this._on(stick, 'pointerup', resetStick);
      this._on(stick, 'pointercancel', resetStick);
    }

    const jumpBtn = document.getElementById('touch-jump');
    if (jumpBtn) {
      this._on(jumpBtn, 'pointerdown', (e) => {
        e.stopPropagation();
        this._setDevice('touch');
        this.jumpQueued = true;
      });
    }
  }

  pollGamepad(dt = 0.016) {
    const pads = navigator.getGamepads?.();
    if (!pads) return;
    const gp = Array.from(pads).find((p) => p && p.connected);
    if (!gp) {
      this.gpMove.x = 0;
      this.gpMove.z = 0;
      this.gpLook.x = 0;
      this.gpLook.y = 0;
      this.gpSprint = false;
      return;
    }

    const dz = (v) => (Math.abs(v) < 0.18 ? 0 : (v - Math.sign(v) * 0.18) / 0.82);
    const lx = dz(gp.axes[0] || 0);
    const ly = dz(gp.axes[1] || 0);
    const rx = dz(gp.axes[2] || 0);
    const ry = dz(gp.axes[3] || 0);

    if (lx || ly || rx || ry || gp.buttons.some((b) => b.pressed)) {
      this._setDevice('gamepad');
    }

    this.gpMove.x = lx;
    this.gpMove.z = -ly;
    this.gpLook.x = rx * 650 * dt;
    this.gpLook.y = ry * 480 * dt;
    this.gpSprint = Boolean(gp.buttons[4]?.pressed || gp.buttons[6]?.pressed);

    const edge = (idx) => Boolean(gp.buttons[idx]?.pressed && !this._prevGpButtons[idx]);
    const rel = (idx) => Boolean(!gp.buttons[idx]?.pressed && this._prevGpButtons[idx]);

    if (edge(0)) this.jumpQueued = true;                // A = Jump
    if (edge(2)) this.callbacks.onTogglePerspective?.(); // X = 1P/3P
    if (edge(3)) this.callbacks.onToggleFly?.();         // Y = Walk/Fly
    if (edge(5)) this.callbacks.onCycleSpeed?.();        // RB = Speed tier
    if (edge(12)) this.callbacks.onTogglePhone?.();      // D-Pad Up = Phone
    if (edge(13)) this.callbacks.onCharWheelStart?.();   // D-Pad Down = Character Wheel
    if (rel(13)) this.callbacks.onCharWheelEnd?.();
    if (edge(14)) this.callbacks.onRadioWheelStart?.();  // D-Pad Left = Radio Wheel
    if (rel(14)) this.callbacks.onRadioWheelEnd?.();
    if (edge(15)) this.callbacks.onZoomMinimap?.();      // D-Pad Right = Zoom Minimap
    if (edge(9)) this.callbacks.onPause?.();             // Start = Pause

    this._prevGpButtons = gp.buttons.map((b) => Boolean(b.pressed));
  }

  requestLock() {
    if (this.isCoarse) return;
    try {
      const p = this.canvas.requestPointerLock?.();
      if (p && typeof p.catch === 'function') p.catch(() => {});
    } catch {}
  }

  exitLock() {
    if (document.pointerLockElement === this.canvas) {
      try { document.exitPointerLock?.(); } catch {}
    }
  }

  consumeLook() {
    const out = { x: this.lookDelta.x + this.gpLook.x, y: this.lookDelta.y + this.gpLook.y };
    this.lookDelta.x = 0;
    this.lookDelta.y = 0;
    this.gpLook.x = 0;
    this.gpLook.y = 0;
    return out;
  }

  consumeJump() {
    const val = this.jumpQueued;
    this.jumpQueued = false;
    return val;
  }

  get moveVector() {
    const kx = (this.keys.has('KeyD') ? 1 : 0) - (this.keys.has('KeyA') ? 1 : 0);
    const kz = (this.keys.has('KeyW') || this.keys.has('ArrowUp') ? 1 : 0)
      - (this.keys.has('KeyS') || this.keys.has('ArrowDown') ? 1 : 0);
    let x = kx + this.moveStick.x + this.gpMove.x;
    let z = kz + this.moveStick.z + this.gpMove.z;
    const len = Math.hypot(x, z);
    if (len > 1) {
      x /= len;
      z /= len;
    }
    return { x, z };
  }

  get keyTurnYaw() {
    return (this.keys.has('ArrowLeft') || this.keys.has('KeyQ') ? 1 : 0)
      - (this.keys.has('ArrowRight') || this.keys.has('KeyE') ? 1 : 0);
  }

  get flyVertical() {
    return (this.keys.has('Space') ? 1 : 0)
      - (this.keys.has('ControlLeft') || this.keys.has('ControlRight') ? 1 : 0);
  }

  get isSprinting() {
    return this.touchSprint || this.gpSprint || this.keys.has('ShiftLeft') || this.keys.has('ShiftRight');
  }

  clearInputs() {
    this.keys.clear();
    this.moveStick.x = 0;
    this.moveStick.z = 0;
    this.lookDelta.x = 0;
    this.lookDelta.y = 0;
    this.gpMove.x = 0;
    this.gpMove.z = 0;
    this.gpLook.x = 0;
    this.gpLook.y = 0;
    this.gpSprint = false;
    this.jumpQueued = false;
    this.touchSprint = false;
    const stick = document.getElementById('joystick');
    if (stick) {
      stick.style.setProperty('--jx', '0px');
      stick.style.setProperty('--jy', '0px');
    }
  }

  dispose() {
    this.clearInputs();
    this.exitLock();
    for (const fn of this._cleanup) fn();
    this._cleanup = [];
  }
}
