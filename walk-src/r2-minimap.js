// GTA V-style dynamic GPS minimap matching R2 rectified layout.json & registration.json.
// Supports 3 zoom modes (Compact rotating, Expanded rotating, FullCampus north-up),
// speed-based scale/tilt, live GPS route projection, and click-to-teleport/waypoint.

export class R2Minimap {
  constructor(canvas, worldMeta, onTeleport) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.meta = worldMeta;
    this.onTeleport = onTeleport;
    this.expanded = false;
    this.zoomMode = 0; // 0 = Compact (heading-up), 1 = Expanded (heading-up), 2 = FullCampus (north-up)
    this.w = 1610;
    this.h = 1260;
    this.waypoint = null; // { id, name, x, z, posPx }
    this.policeCones = []; // [{ px, pz, yaw, radiusPx }]
    this.badgeMarkers = []; // [[px, pz], ...]

    this.baseCanvas = document.createElement('canvas');
    this.baseCanvas.width = 644;
    this.baseCanvas.height = 504;
    this._renderStaticPlan();

    this.canvas.addEventListener('click', (e) => this._handleClick(e));
  }

  _renderStaticPlan() {
    const c = this.baseCanvas;
    const ctx = c.getContext('2d');
    const sx = c.width / this.w;
    const sy = c.height / this.h;

    ctx.fillStyle = '#0e222d';
    ctx.fillRect(0, 0, c.width, c.height);

    const poly = (this.meta.registration.map_to_image || []).slice(0, 12);
    if (poly.length >= 3) {
      ctx.beginPath();
      poly.forEach(([px, pz], idx) => {
        if (idx === 0) ctx.moveTo(px * sx, pz * sy);
        else ctx.lineTo(px * sx, pz * sy);
      });
      ctx.closePath();
      ctx.fillStyle = '#1b3b49';
      ctx.fill();
      ctx.strokeStyle = '#3fb5a8';
      ctx.lineWidth = 2;
      ctx.stroke();
    }

    // Main roads & plaza
    ctx.fillStyle = '#2d5162';
    const roads = [
      [344, 100, 22, 1000], [602, 105, 30, 1000], [930, 100, 32, 1000],
      [370, 434, 830, 18], [60, 1087, 1480, 38], [654, 658, 261, 396],
      [640, 365, 280, 49], [1200, 750, 22, 339],
    ];
    for (const [x, y, w, h] of roads) {
      ctx.fillRect(x * sx, y * sy, w * sx, h * sy);
    }

    // Running track & pitch
    this._roundRect(ctx, 1194 * sx, 141 * sy, 321 * sx, 617 * sy, 64 * sx, '#9e4e41');
    this._roundRect(ctx, 1222 * sx, 170 * sy, 265 * sx, 558 * sy, 52 * sx, '#356a52');
    ctx.fillStyle = '#2b5944';
    ctx.fillRect(1240 * sx, 264 * sy, 226 * sx, 351 * sy);

    // Courts (north 9 & south 4)
    ctx.fillStyle = '#b4623e';
    for (let i = 0; i < 3; i++) {
      for (let j = 0; j < 3; j++) {
        ctx.fillRect((1011 + i * 60) * sx, (140 + j * 103) * sy, 55 * sx, 97 * sy);
      }
    }
    for (let i = 0; i < 4; i++) {
      ctx.fillRect((1240 + i * 68) * sx, 760 * sy, 63 * sx, 94 * sy);
    }

    // Building footprints
    for (const blk of Object.values(this.meta.layout.blocks)) {
      const [l, r, t, b] = blk.rect;
      ctx.fillStyle = blk.group === 'L' ? '#d16549' : blk.group === 'A' ? '#6cb8d8' : '#4a8ea8';
      ctx.fillRect(l * sx, t * sy, (r - l) * sx, (b - t) * sy);
    }

    ctx.font = '600 13px "Microsoft YaHei", system-ui, sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const labels = [
      [782, 632, '主楼', '#fff'],
      [782, 855, '广场', '#d6f2ff'],
      [485, 705, '西翼', '#d6f2ff'],
      [1082, 710, '东翼', '#d6f2ff'],
      [505, 260, '食府', '#fff'],
      [490, 474, '红楼', '#fff'],
      [1355, 438, '田径场', '#fff'],
      [225, 530, '西侧楼群', '#d6f2ff'],
      [785, 245, '后园', '#d6f2ff'],
      [1470, 1106, '校门', '#d6f2ff'],
    ];
    for (const [x, y, txt, color] of labels) {
      ctx.fillStyle = color;
      ctx.fillText(txt, x * sx, y * sy);
    }
  }

  _roundRect(ctx, x, y, w, h, r, fill) {
    ctx.beginPath();
    ctx.roundRect(x, y, w, h, r);
    ctx.fillStyle = fill;
    ctx.fill();
  }

  _handleClick(e) {
    const rect = this.canvas.getBoundingClientRect();
    const nx = (e.clientX - rect.left) / rect.width;
    const ny = (e.clientY - rect.top) / rect.height;
    const px = nx * this.w;
    const pz = ny * this.h;

    if (!this.expanded) {
      this.cycleZoom();
      return;
    }

    let best = null;
    let bestD = 135;
    for (const s of this.meta.spawns) {
      const d = Math.hypot(s.posPx[0] - px, s.posPx[1] - pz);
      if (d < bestD) {
        bestD = d;
        best = s;
      }
    }
    if (best) {
      this.onTeleport?.(best.id);
      this.setExpanded(false);
    }
  }

  cycleZoom() {
    this.zoomMode = (this.zoomMode + 1) % 3;
    this.setExpanded(this.zoomMode === 2);
    return this.zoomMode;
  }

  setExpanded(flag) {
    this.expanded = flag;
    if (flag) this.zoomMode = 2;
    else if (this.zoomMode === 2) this.zoomMode = 0;
    this.canvas.parentElement?.classList.toggle('expanded', flag);
  }

  setWaypoint(spawnObj) {
    this.waypoint = spawnObj || null;
  }

  setPoliceCones(cones) {
    this.policeCones = Array.isArray(cones) ? cones : [];
  }

  setBadgeMarkers(markers) {
    this.badgeMarkers = Array.isArray(markers) ? markers : [];
  }

  getGpsInfo(worldX, worldZ) {
    if (!this.waypoint) return null;
    const dist = Math.hypot(this.waypoint.x - worldX, this.waypoint.z - worldZ);
    return { label: this.waypoint.name, distMeters: dist };
  }

  _drawOverlayMarkers(ctx, sx, sy) {
    for (const [bx, bz] of this.badgeMarkers) {
      ctx.beginPath();
      ctx.arc(bx * sx, bz * sy, 3.2, 0, Math.PI * 2);
      ctx.fillStyle = '#fbbf24';
      ctx.fill();
    }
    const pulseBlue = (Math.floor(performance.now() / 220) % 2) === 0;
    for (const c of this.policeCones) {
      const cx = c.px * sx;
      const cy = c.pz * sy;
      const r = (c.radiusPx || 45) * sx;
      ctx.beginPath();
      ctx.moveTo(cx, cy);
      ctx.arc(cx, cy, r, c.yaw - 0.55, c.yaw + 0.55);
      ctx.closePath();
      ctx.fillStyle = pulseBlue ? 'rgba(59, 130, 246, 0.34)' : 'rgba(239, 68, 68, 0.34)';
      ctx.fill();
    }
  }

  draw(worldX, worldZ, yaw, speedMps = 0) {
    const ctx = this.ctx;
    const cw = this.canvas.width;
    const ch = this.canvas.height;
    ctx.clearRect(0, 0, cw, ch);

    const bw = this.baseCanvas.width;
    const bh = this.baseCanvas.height;
    const sx = bw / this.w;
    const sy = bh / this.h;
    const [ppx, ppz] = this.meta.worldToPx(worldX, worldZ);

    const isFull = this.expanded || this.zoomMode === 2;
    if (isFull) {
      ctx.drawImage(this.baseCanvas, 0, 0, cw, ch);
      const csx = cw / this.w;
      const csy = ch / this.h;
      this._drawOverlayMarkers(ctx, csx, csy);

      for (const s of this.meta.spawns) {
        const mx = s.posPx[0] * csx;
        const my = s.posPx[1] * csy;
        ctx.beginPath();
        ctx.arc(mx, my, 4.5, 0, Math.PI * 2);
        ctx.fillStyle = this.waypoint?.id === s.id ? '#a855f7' : '#22d3ee';
        ctx.fill();
        ctx.strokeStyle = '#ffffff';
        ctx.lineWidth = 1.6;
        ctx.stroke();
      }

      const x = Math.max(6, Math.min(cw - 6, ppx * csx));
      const y = Math.max(6, Math.min(ch - 6, ppz * csy));
      if (this.waypoint) {
        this._drawGpsRoute(ctx, x, y, this.waypoint.posPx[0] * csx, this.waypoint.posPx[1] * csy);
      }
      this._drawPlayerCone(ctx, x, y, Math.atan2(-Math.cos(yaw), -Math.sin(yaw)), 28);
      return;
    }

    // GTA V rotating heading-up local radar camera
    const speedZoom = Math.min(0.45, speedMps / 45);
    const zoomScale = (this.zoomMode === 1 ? 1.55 : 2.35) - speedZoom;
    const pxOnBase = ppx * sx;
    const pyOnBase = ppz * sy;

    ctx.save();
    ctx.fillStyle = '#0e222d';
    ctx.fillRect(0, 0, cw, ch);
    ctx.translate(cw * 0.5, ch * 0.62);
    // Rotate so camera forward points straight up (-Y on canvas)
    const forwardCanvasAngle = Math.atan2(-Math.cos(yaw), -Math.sin(yaw));
    ctx.rotate(-Math.PI * 0.5 - forwardCanvasAngle);
    ctx.scale(zoomScale, zoomScale);
    ctx.translate(-pxOnBase, -pyOnBase);
    ctx.drawImage(this.baseCanvas, 0, 0);
    this._drawOverlayMarkers(ctx, sx, sy);

    if (this.waypoint) {
      this._drawGpsRoute(ctx, pxOnBase, pyOnBase, this.waypoint.posPx[0] * sx, this.waypoint.posPx[1] * sy);
    }
    ctx.restore();

    // Subtle speed-based 3D tilt visual feedback via CSS perspective
    const tilt = Math.min(18, speedMps * 0.9);
    this.canvas.style.transform = `perspective(520px) rotateX(${tilt.toFixed(1)}deg)`;

    // Player arrow fixed near lower-center pointing up
    this._drawPlayerCone(ctx, cw * 0.5, ch * 0.62, -Math.PI * 0.5, 22);
  }

  _drawGpsRoute(ctx, x1, y1, x2, y2) {
    ctx.save();
    ctx.beginPath();
    ctx.setLineDash([7, 5]);
    ctx.moveTo(x1, y1);
    ctx.lineTo(x2, y2);
    ctx.strokeStyle = '#c084fc';
    ctx.lineWidth = 3;
    ctx.stroke();
    ctx.setLineDash([]);
    ctx.beginPath();
    ctx.arc(x2, y2, 6, 0, Math.PI * 2);
    ctx.fillStyle = '#a855f7';
    ctx.fill();
    ctx.strokeStyle = '#fff';
    ctx.lineWidth = 2;
    ctx.stroke();
    ctx.restore();
  }

  _drawPlayerCone(ctx, x, y, dirAngle, radius) {
    ctx.save();
    ctx.translate(x, y);
    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.arc(0, 0, radius, dirAngle - 0.5, dirAngle + 0.5);
    ctx.closePath();
    const grad = ctx.createRadialGradient(0, 0, 2, 0, 0, radius);
    grad.addColorStop(0, 'rgba(255, 255, 255, 0.52)');
    grad.addColorStop(1, 'rgba(255, 255, 255, 0.04)');
    ctx.fillStyle = grad;
    ctx.fill();

    ctx.rotate(dirAngle);
    ctx.beginPath();
    ctx.moveTo(8, 0);
    ctx.lineTo(-5, -5);
    ctx.lineTo(-2.5, 0);
    ctx.lineTo(-5, 5);
    ctx.closePath();
    ctx.fillStyle = '#ffffff';
    ctx.fill();
    ctx.strokeStyle = '#0f172a';
    ctx.lineWidth = 1.5;
    ctx.stroke();
    ctx.restore();
  }
}
