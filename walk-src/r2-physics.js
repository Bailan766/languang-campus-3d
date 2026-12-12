// Ultra-fast O(1) collision, skybridge pass-through, and exact analytic stair/ground elevation for R2.
// Eliminates brute-force 32,000-triangle per-frame raycasting while matching campus.py heights exactly.

function pointInPolygon(x, z, poly) {
  let inside = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const xi = poly[i][0], zi = poly[i][1];
    const xj = poly[j][0], zj = poly[j][1];
    const intersect = ((zi > z) !== (zj > z)) && (x < ((xj - xi) * (z - zi)) / (zj - zi + 1e-12) + xi);
    if (intersect) inside = !inside;
  }
  return inside;
}

function clampToPolygon(x, z, poly, inset = 0.6) {
  let bestDistSq = Infinity;
  let bestX = x;
  let bestZ = z;
  let cx = 0, cz = 0;
  for (const pt of poly) { cx += pt[0]; cz += pt[1]; }
  cx /= poly.length;
  cz /= poly.length;

  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const ax = poly[j][0], az = poly[j][1];
    const bx = poly[i][0], bz = poly[i][1];
    const abx = bx - ax, abz = bz - az;
    const lenSq = abx * abx + abz * abz || 1;
    const t = Math.max(0, Math.min(1, ((x - ax) * abx + (z - az) * abz) / lenSq));
    const px = ax + abx * t;
    const pz = az + abz * t;
    const dx = x - px, dz = z - pz;
    const dSq = dx * dx + dz * dz;
    if (dSq < bestDistSq) {
      bestDistSq = dSq;
      bestX = px;
      bestZ = pz;
    }
  }
  const toCx = cx - bestX;
  const toCz = cz - bestZ;
  const toLen = Math.hypot(toCx, toCz) || 1;
  return [bestX + (toCx / toLen) * inset, bestZ + (toCz / toLen) * inset];
}

export class R2Physics {
  constructor(worldMeta) {
    this.meta = worldMeta;
    this.playerRadius = 0.36;
    this.eyeHeight = 1.70;
    this.maxStepHeight = 0.44;
    this.boxes = [];
    this._buildColliders();
  }

  _addPxBox(l, r, b, f, maxY, label) {
    const [xMin, zMin] = this.meta.pxToWorld(l, b);
    const [xMax, zMax] = this.meta.pxToWorld(r, f);
    this.boxes.push({
      xMin: Math.min(xMin, xMax),
      xMax: Math.max(xMin, xMax),
      zMin: Math.min(zMin, zMax),
      zMax: Math.max(zMin, zMax),
      maxY: this.meta.rawHeightToWorld(maxY),
      label,
    });
  }

  _buildColliders() {
    const { blocks } = this.meta.layout;
    for (const [key, blk] of Object.entries(blocks)) {
      const [l, r, b, f] = blk.rect;
      if (blk.group === 'L') {
        // Skybridges are elevated (slabs start at 3.85m); only collide with support pillars
        const along = (f - b) > (r - l);
        const span = Math.max(r - l, f - b);
        const count = 1 + Math.ceil(span / 16);
        for (let i = 0; i < count; i++) {
          const t = count === 1 ? 0.5 : 0.025 + (0.95 * i) / (count - 1);
          for (const s of [0, 1]) {
            const x = along ? (s === 0 ? l + 1 : r - 1) : l + t * (r - l);
            const z = along ? b + t * (f - b) : (s === 0 ? b + 1 : f - 1);
            this._addPxBox(x - 0.65, x + 0.65, z - 0.65, z + 0.65, blk.height, `${key}_pillar`);
          }
        }
        continue;
      }
      this._addPxBox(l, r, b, f, blk.height, key);
    }

    // Landmark ground obstacles
    this._addPxBox(774, 790, 761, 777, 0.72, 'flag_podium');
    this._addPxBox(776, 804, 1109, 1137, 6.4, 'plaza_sculpture');
    this._addPxBox(1482, 1487, 1079, 1133, 2.75, 'gate_name_wall');
    this._addPxBox(751, 828, 131, 136, 3.72, 'garden_wall');
  }

  attachScene() {
    // No heavy mesh raycasting needed — analyticGround matches campus.py geometry in O(1)
  }

  analyticGround(wx, wz) {
    const [px, pz] = this.meta.worldToPx(wx, wz);
    const s = this.meta.uniformScale;
    let h = 0.02;

    // Paved courtyards & roads
    if (pz >= 1078 && pz <= 1134 && px >= 60 && px <= 1551) h = Math.max(h, 0.12);
    if (px >= 1478 && px <= 1634 && pz >= 982 && pz <= 1236) h = Math.max(h, 0.155);

    // Main plaza terrace
    if (px >= 654 && px <= 915 && pz >= 659 && pz <= 1053) h = Math.max(h, 0.10);
    if (px >= 752 && px <= 830 && pz >= 1052 && pz <= 1095) h = Math.max(h, 0.11);

    // Main building 6 entrance steps (campus.py line 96)
    if (px >= 736 && px <= 827 && pz >= 660 && pz <= 685) {
      for (let j = 0; j < 6; j++) {
        if (px >= 743 - j && px <= 820 + j && pz >= 661 && pz <= 676 + (5 - j) * 1.5) {
          h = Math.max(h, 0.18 * (j + 1));
        }
      }
    }

    // Dining hall 5 entrance steps (campus.py line 133)
    if (px >= 445 && px <= 566 && pz >= 318 && pz <= 342) {
      for (let j = 0; j < 5; j++) {
        if (px >= 456 - j * 2 && px <= 555 + j * 2 && pz >= 319 && pz <= 339 - j * 3) {
          h = Math.max(h, 0.22 + j * 0.17);
        }
      }
    }

    // Sports track & courts
    if (px >= 1194 && px <= 1515 && pz >= 141 && pz <= 758) h = Math.max(h, 0.09);
    if (px >= 1007 && px <= 1193 && pz >= 141 && pz <= 451) h = Math.max(h, 0.088);
    if (px >= 1239 && px <= 1512 && pz >= 760 && pz <= 859) h = Math.max(h, 0.088);
    // Rear garden north terrace
    if (px >= 749 && px <= 830 && pz >= 129 && pz <= 164) h = Math.max(h, 0.14);

    return h * s;
  }

  sampleGround(wx, wz) {
    return this.analyticGround(wx, wz);
  }

  isInsideAllowedArea(wx, wz) {
    const g = this.meta.gateApronBounds;
    if (wx >= g.xMin && wx <= g.xMax && wz >= g.zMin && wz <= g.zMax) {
      return true;
    }
    return pointInPolygon(wx, wz, this.meta.campusPolygon);
  }

  isBlocked(wx, wz, feetY = 0) {
    const r = this.playerRadius;
    for (let i = 0; i < this.boxes.length; i++) {
      const box = this.boxes[i];
      if (feetY > box.maxY - 0.15) continue;
      if (wx + r > box.xMin && wx - r < box.xMax && wz + r > box.zMin && wz - r < box.zMax) {
        return box;
      }
    }
    return null;
  }

  resolveHorizontal(pos, dx, dz) {
    const total = Math.hypot(dx, dz);
    const steps = Math.max(1, Math.ceil(total / 0.16));
    const sx = dx / steps;
    const sz = dz / steps;
    let collided = false;

    for (let i = 0; i < steps; i++) {
      const nextX = pos.x + sx;
      if (!this.isBlocked(nextX, pos.z, pos.y) && this.isInsideAllowedArea(nextX, pos.z)) {
        pos.x = nextX;
      } else {
        collided = true;
      }
      const nextZ = pos.z + sz;
      if (!this.isBlocked(pos.x, nextZ, pos.y) && this.isInsideAllowedArea(pos.x, nextZ)) {
        pos.z = nextZ;
      } else {
        collided = true;
      }
    }

    if (!this.isInsideAllowedArea(pos.x, pos.z)) {
      const [cx, cz] = clampToPolygon(pos.x, pos.z, this.meta.campusPolygon, 1.2);
      pos.x = cx;
      pos.z = cz;
      collided = true;
    }
    return collided;
  }

  // Exact fast slab ray-vs-AABB clearance for third-person camera boom arm (prevents wall clipping)
  cameraClearance(ox, oy, oz, dx, dy, dz, maxDist) {
    let best = maxDist;
    const invX = Math.abs(dx) > 1e-6 ? 1 / dx : 1e9;
    const invY = Math.abs(dy) > 1e-6 ? 1 / dy : 1e9;
    const invZ = Math.abs(dz) > 1e-6 ? 1 / dz : 1e9;

    for (let i = 0; i < this.boxes.length; i++) {
      const b = this.boxes[i];
      let t1 = (b.xMin - 0.15 - ox) * invX;
      let t2 = (b.xMax + 0.15 - ox) * invX;
      let tmin = Math.min(t1, t2);
      let tmax = Math.max(t1, t2);

      t1 = (-0.2 - oy) * invY;
      t2 = (b.maxY + 0.1 - oy) * invY;
      tmin = Math.max(tmin, Math.min(t1, t2));
      tmax = Math.min(tmax, Math.max(t1, t2));

      t1 = (b.zMin - 0.15 - oz) * invZ;
      t2 = (b.zMax + 0.15 - oz) * invZ;
      tmin = Math.max(tmin, Math.min(t1, t2));
      tmax = Math.min(tmax, Math.max(t1, t2));

      if (tmax >= Math.max(0.05, tmin) && tmin < best && tmin > 0.05) {
        best = Math.max(0.55, tmin - 0.28);
      }
    }
    return best;
  }
}
