// Lightweight 2D vector radar minimap matching R2 rectified layout.json & registration.json.
// Supports click-to-teleport on landmark markers when expanded.

export class R2Minimap {
  constructor(canvas, worldMeta, onTeleport) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.meta = worldMeta;
    this.onTeleport = onTeleport;
    this.expanded = false;
    this.w = 1610;
    this.h = 1260;

    // Pre-render static campus vector plan onto an offscreen canvas for 60fps blitting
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

    ctx.fillStyle = '#e7f0f3';
    ctx.fillRect(0, 0, c.width, c.height);

    // Campus outer polygon
    const poly = (this.meta.registration.map_to_image || []).slice(0, 12);
    if (poly.length >= 3) {
      ctx.beginPath();
      poly.forEach(([px, pz], idx) => {
        if (idx === 0) ctx.moveTo(px * sx, pz * sy);
        else ctx.lineTo(px * sx, pz * sy);
      });
      ctx.closePath();
      ctx.fillStyle = '#dce9de';
      ctx.fill();
      ctx.strokeStyle = '#2d6d68';
      ctx.lineWidth = 2;
      ctx.stroke();
    }

    // Main roads & plaza
    ctx.fillStyle = '#f8faf8';
    const roads = [
      [344, 100, 22, 1000], [602, 105, 30, 1000], [930, 100, 32, 1000],
      [370, 434, 830, 18], [60, 1087, 1480, 38], [654, 658, 261, 396],
      [640, 365, 280, 49], [1200, 750, 22, 339],
    ];
    for (const [x, y, w, h] of roads) {
      ctx.fillRect(x * sx, y * sy, w * sx, h * sy);
    }

    // Running track & pitch
    this._roundRect(ctx, 1194 * sx, 141 * sy, 321 * sx, 617 * sy, 64 * sx, '#c97260');
    this._roundRect(ctx, 1222 * sx, 170 * sy, 265 * sx, 558 * sy, 52 * sx, '#8db689');
    ctx.fillStyle = '#73a576';
    ctx.fillRect(1240 * sx, 264 * sy, 226 * sx, 351 * sy);

    // Courts (north 9 & south 4)
    ctx.fillStyle = '#d88860';
    for (let i = 0; i < 3; i++) {
      for (let j = 0; j < 3; j++) {
        ctx.fillRect((1011 + i * 60) * sx, (140 + j * 103) * sy, 55 * sx, 97 * sy);
      }
    }
    for (let i = 0; i < 4; i++) {
      ctx.fillRect((1240 + i * 68) * sx, 760 * sy, 63 * sx, 94 * sy);
    }

    // All building blocks
    for (const blk of Object.values(this.meta.layout.blocks)) {
      const [l, r, t, b] = blk.rect;
      ctx.fillStyle = blk.group === 'L' ? '#d16549' : blk.group === 'A' ? '#14445a' : '#356679';
      ctx.fillRect(l * sx, t * sy, (r - l) * sx, (b - t) * sy);
    }

    // Compact Chinese labels
    ctx.font = '600 13px "Microsoft YaHei", system-ui, sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const labels = [
      [782, 632, '主楼', '#fff'],
      [782, 855, '广场', '#163c4f'],
      [485, 705, '西翼', '#163c4f'],
      [1082, 710, '东翼', '#163c4f'],
      [505, 260, '食府', '#fff'],
      [490, 474, '红楼', '#fff'],
      [1355, 438, '田径场', '#fff'],
      [225, 530, '西侧楼群', '#163c4f'],
      [785, 245, '后园', '#163c4f'],
      [1470, 1106, '校门', '#163c4f'],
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
      this.setExpanded(true);
      return;
    }

    // Find nearest spawn point within click radius
    let best = null;
    let bestD = 120;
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

  setExpanded(flag) {
    this.expanded = flag;
    this.canvas.parentElement?.classList.toggle('expanded', flag);
  }

  draw(worldX, worldZ, yaw) {
    const ctx = this.ctx;
    const cw = this.canvas.width;
    const ch = this.canvas.height;
    ctx.clearRect(0, 0, cw, ch);
    ctx.drawImage(this.baseCanvas, 0, 0, cw, ch);

    const sx = cw / this.w;
    const sy = ch / this.h;

    // Draw clickable landmark dots when expanded
    if (this.expanded) {
      for (const s of this.meta.spawns) {
        const mx = s.posPx[0] * sx;
        const my = s.posPx[1] * sy;
        ctx.beginPath();
        ctx.arc(mx, my, 4.5, 0, Math.PI * 2);
        ctx.fillStyle = '#0c5c75';
        ctx.fill();
        ctx.strokeStyle = '#ffffff';
        ctx.lineWidth = 1.6;
        ctx.stroke();
      }
    }

    // Player position & heading cone
    const [ppx, ppz] = this.meta.worldToPx(worldX, worldZ);
    const x = Math.max(6, Math.min(cw - 6, ppx * sx));
    const y = Math.max(6, Math.min(ch - 6, ppz * sy));

    // Forward vector in world XZ is (-sin(yaw), -cos(yaw)), which maps directly to canvas (+x right, +y down)
    const dirAngle = Math.atan2(-Math.cos(yaw), -Math.sin(yaw));
    ctx.save();
    ctx.translate(x, y);

    ctx.beginPath();
    ctx.moveTo(0, 0);
    ctx.arc(0, 0, this.expanded ? 28 : 24, dirAngle - 0.52, dirAngle + 0.52);
    ctx.closePath();
    const grad = ctx.createRadialGradient(0, 0, 2, 0, 0, 28);
    grad.addColorStop(0, 'rgba(208, 66, 44, 0.52)');
    grad.addColorStop(1, 'rgba(208, 66, 44, 0.04)');
    ctx.fillStyle = grad;
    ctx.fill();

    // Player dot
    ctx.beginPath();
    ctx.arc(0, 0, 5.2, 0, Math.PI * 2);
    ctx.fillStyle = '#d43f2a';
    ctx.fill();
    ctx.strokeStyle = '#ffffff';
    ctx.lineWidth = 2;
    ctx.stroke();
    ctx.restore();
  }
}
