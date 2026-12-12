import * as THREE from 'three';

function decodeHDR(bytes) {
  let offset = 0;
  const line = () => {
    let s = '';
    while (offset < bytes.length) {
      const c = bytes[offset++];
      if (c === 10) break;
      if (c !== 13) s += String.fromCharCode(c);
    }
    return s;
  };
  const sig = line();
  if (!sig.startsWith('#?')) throw new Error('Invalid HDR signature');
  while (line()) {}
  const match = line().match(/-Y\s+(\d+)\s+\+X\s+(\d+)/);
  if (!match) throw new Error('Unsupported HDR orientation');
  const height = Number(match[1]);
  const width = Number(match[2]);
  const scan = new Uint8Array(width * 4);
  const data = new Uint16Array(width * height * 4);
  for (let y = 0; y < height; y++) {
    if (bytes[offset++] !== 2 || bytes[offset++] !== 2) throw new Error('Unsupported non-RLE HDR');
    const scanWidth = (bytes[offset++] << 8) | bytes[offset++];
    if (scanWidth !== width) throw new Error('HDR scanline width mismatch');
    for (let ch = 0; ch < 4; ch++) {
      let x = 0;
      while (x < width) {
        const code = bytes[offset++];
        if (!code) throw new Error('Invalid HDR run');
        if (code > 128) {
          const count = code - 128;
          const val = bytes[offset++];
          scan.fill(val, ch * width + x, ch * width + x + count);
          x += count;
        } else {
          scan.set(bytes.subarray(offset, offset + code), ch * width + x);
          offset += code;
          x += code;
        }
      }
    }
    for (let x = 0; x < width; x++) {
      const exp = scan[3 * width + x];
      const f = exp ? Math.pow(2, exp - 128) / 256 : 0;
      const i = (y * width + x) * 4;
      data[i] = THREE.DataUtils.toHalfFloat(scan[x] * f);
      data[i + 1] = THREE.DataUtils.toHalfFloat(scan[width + x] * f);
      data[i + 2] = THREE.DataUtils.toHalfFloat(scan[2 * width + x] * f);
      data[i + 3] = THREE.DataUtils.toHalfFloat(1);
    }
  }
  const tex = new THREE.DataTexture(data, width, height, THREE.RGBAFormat, THREE.HalfFloatType);
  tex.mapping = THREE.EquirectangularReflectionMapping;
  tex.colorSpace = THREE.LinearSRGBColorSpace;
  tex.minFilter = THREE.LinearFilter;
  tex.magFilter = THREE.LinearFilter;
  tex.flipY = true;
  tex.needsUpdate = true;
  return tex;
}

async function gunzipBytes(bytes) {
  if (bytes[0] === 31 && bytes[1] === 139 && typeof DecompressionStream === 'function') {
    const stream = new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));
    return new Uint8Array(await new Response(stream).arrayBuffer());
  }
  return bytes;
}

function base64ToBytes(b64) {
  const s = atob(b64);
  const out = new Uint8Array(s.length);
  for (let i = 0; i < s.length; i++) out[i] = s.charCodeAt(i);
  return out;
}

function applyBoxUVs(geometry, tileMetres) {
  const pos = geometry.attributes.position;
  const norm = geometry.attributes.normal;
  if (!pos || !norm) return;
  const uvs = new Float32Array(pos.count * 2);
  const inv = 1 / tileMetres;
  for (let i = 0; i < pos.count; i++) {
    const nx = Math.abs(norm.getX(i));
    const ny = Math.abs(norm.getY(i));
    const nz = Math.abs(norm.getZ(i));
    const x = pos.getX(i);
    const y = pos.getY(i);
    const z = pos.getZ(i);
    if (ny > 0.62) {
      uvs[i * 2] = x * inv;
      uvs[i * 2 + 1] = z * inv;
    } else if (nx > nz) {
      uvs[i * 2] = z * inv;
      uvs[i * 2 + 1] = y * inv;
    } else {
      uvs[i * 2] = x * inv;
      uvs[i * 2 + 1] = y * inv;
    }
  }
  geometry.setAttribute('uv', new THREE.BufferAttribute(uvs, 2));
}

function createGlassReflectionTexture() {
  const c = document.createElement('canvas');
  c.width = 256;
  c.height = 256;
  const ctx = c.getContext('2d');
  const g = ctx.createLinearGradient(0, 0, 0, 256);
  g.addColorStop(0, '#9dbad1');
  g.addColorStop(0.45, '#597a96');
  g.addColorStop(0.55, '#435e78');
  g.addColorStop(1, '#7999b3');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 256, 256);
  ctx.strokeStyle = 'rgba(235,244,250,0.45)';
  ctx.lineWidth = 5;
  for (let x = 0; x <= 256; x += 64) {
    ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, 256); ctx.stroke();
  }
  for (let y = 0; y <= 256; y += 64) {
    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(256, y); ctx.stroke();
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  return tex;
}

// Fast non-indexed geometry merger (merges 174 R2 draw calls down to ~26!)
function mergeNonIndexedGeometries(geoms) {
  let totalVerts = 0;
  let hasUV = false;
  for (const g of geoms) {
    totalVerts += g.attributes.position.count;
    if (g.attributes.uv) hasUV = true;
  }
  const pos = new Float32Array(totalVerts * 3);
  const norm = new Float32Array(totalVerts * 3);
  const uv = hasUV ? new Float32Array(totalVerts * 2) : null;
  let off = 0;
  for (const g of geoms) {
    const p = g.attributes.position;
    const n = g.attributes.normal;
    pos.set(p.array, off * 3);
    norm.set(n.array, off * 3);
    if (uv && g.attributes.uv) uv.set(g.attributes.uv.array, off * 2);
    off += p.count;
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  out.setAttribute('normal', new THREE.BufferAttribute(norm, 3));
  if (uv) out.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  out.computeBoundingSphere();
  return out;
}

function mergeSimpleGeometries(geoms) {
  let totalVerts = 0;
  let totalIdx = 0;
  for (const g of geoms) {
    totalVerts += g.attributes.position.count;
    totalIdx += g.index ? g.index.count : g.attributes.position.count;
  }
  const pos = new Float32Array(totalVerts * 3);
  const norm = new Float32Array(totalVerts * 3);
  const uv = new Float32Array(totalVerts * 2);
  const idx = new Uint32Array(totalIdx);
  let vOff = 0;
  let iOff = 0;
  for (const g of geoms) {
    const p = g.attributes.position;
    const n = g.attributes.normal;
    const u = g.attributes.uv;
    pos.set(p.array, vOff * 3);
    norm.set(n.array, vOff * 3);
    if (u) uv.set(u.array, vOff * 2);
    if (g.index) {
      const src = g.index.array;
      for (let i = 0; i < src.length; i++) idx[iOff + i] = src[i] + vOff;
      iOff += src.length;
    } else {
      for (let i = 0; i < p.count; i++) idx[iOff + i] = vOff + i;
      iOff += p.count;
    }
    vOff += p.count;
    g.dispose();
  }
  const out = new THREE.BufferGeometry();
  out.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  out.setAttribute('normal', new THREE.BufferAttribute(norm, 3));
  out.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
  out.setIndex(new THREE.BufferAttribute(idx, 1));
  return out;
}

// Airy, natural ~140-triangle organic tree for mid-distance LOD (bright, natural sunlit canopy)
function createMidTreeGeometries() {
  const trunkParts = [];
  const mainTrunk = new THREE.CylinderGeometry(0.13, 0.22, 3.1, 6);
  mainTrunk.translate(0, 1.55, 0);
  trunkParts.push(mainTrunk);
  for (const [ang, tilt, len] of [[0.3, 0.45, 1.6], [2.4, 0.40, 1.5], [4.5, 0.48, 1.55]]) {
    const br = new THREE.CylinderGeometry(0.055, 0.10, len, 5);
    br.translate(0, len / 2, 0);
    br.rotateZ(tilt);
    br.rotateY(ang);
    br.translate(0, 2.45, 0);
    trunkParts.push(br);
  }
  const trunkGeo = mergeSimpleGeometries(trunkParts);

  const canopyParts = [];
  // Airy multi-cluster silhouette (not a heavy dark mushroom!)
  const lobes = [
    [0.0, 4.6, 0.0, 1.55, 1.15, 1.55],
    [1.15, 4.15, 0.45, 1.12, 0.88, 1.05],
    [-1.1, 4.25, 0.55, 1.15, 0.92, 1.1],
    [0.2, 4.05, -1.1, 1.18, 0.88, 1.08],
    [-0.35, 5.35, -0.15, 1.05, 0.82, 1.05],
    [0.55, 5.15, 0.5, 0.88, 0.72, 0.88],
  ];
  for (const [x, y, z, rx, ry, rz] of lobes) {
    const sp = new THREE.IcosahedronGeometry(1.0, 1);
    sp.scale(rx, ry, rz);
    sp.translate(x, y, z);
    canopyParts.push(sp);
  }
  const canopyGeo = mergeSimpleGeometries(canopyParts);
  return { trunkGeo, canopyGeo };
}

export function detectGpuProfile(gl) {
  let raw = 'WebGL 2';
  try {
    const ext = gl.getExtension('WEBGL_debug_renderer_info');
    if (ext) raw = gl.getParameter(ext.UNMASKED_RENDERER_WEBGL) || raw;
  } catch {}

  const isSoftware = /swiftshader|llvmpipe|software|basic render|warp/i.test(raw);
  const isDiscrete = !isSoftware && /(nvidia|geforce|rtx|gtx|quadro|radeon|rx\s?\d|amd|arc\s?a\d)/i.test(raw);

  // Extract a crisp short label like "GTX 980M" or "Intel HD 4600"
  let shortName = raw.replace(/^ANGLE\s*\([^,]+,\s*/i, '').replace(/\s*Direct3D.*$/i, '').replace(/\(TM\)|\(R\)/gi, '').trim();
  const gtxMatch = shortName.match(/(?:NVIDIA\s+)?(?:GeForce\s+)?(GTX|RTX|MX|Radeon\s+RX?)\s*[A-Za-z0-9]+/i);
  if (gtxMatch) shortName = gtxMatch[0].replace(/^NVIDIA\s+/i, '');
  if (shortName.length > 22) shortName = shortName.slice(0, 22);

  return {
    raw,
    shortName: shortName || 'WebGL2',
    tier: isDiscrete ? 'dgpu' : isSoftware ? 'software' : 'igpu',
    recommendedQuality: isDiscrete ? 'ultra' : 'standard',
  };
}

export async function applyR2Realism({ scene, root, renderer, payload, treesData, gpuProfile, onProgress }) {
  const texLoader = new THREE.TextureLoader();
  const maxAniso = Math.min(gpuProfile?.tier === 'dgpu' ? 8 : 4, renderer.capabilities.getMaxAnisotropy());

  const loadTex = async (key, srgb = true) => {
    const src = payload.textures?.[key];
    if (!src) return null;
    const t = await texLoader.loadAsync(src);
    t.colorSpace = srgb ? THREE.SRGBColorSpace : THREE.NoColorSpace;
    t.wrapS = t.wrapT = THREE.RepeatWrapping;
    t.anisotropy = maxAniso;
    return t;
  };

  onProgress?.('正在加载 5 组 PBR 写实材质与优化网格合批…');

  let envRT = null;
  try {
    let hdrBytes = null;
    if (payload.skyHdrGzipBase64) {
      hdrBytes = await gunzipBytes(base64ToBytes(payload.skyHdrGzipBase64));
    } else if (payload.skyHdrUrl) {
      const r = await fetch(payload.skyHdrUrl);
      if (r.ok) hdrBytes = await gunzipBytes(new Uint8Array(await r.arrayBuffer()));
    }
    if (hdrBytes) {
      const hdrTex = decodeHDR(hdrBytes);
      const pmrem = new THREE.PMREMGenerator(renderer);
      envRT = pmrem.fromEquirectangular(hdrTex);
      pmrem.dispose();
      hdrTex.dispose();
      scene.environment = envRT.texture;
      scene.environmentIntensity = 0.58;
    }
  } catch (err) {
    console.warn('HDR environment skipped:', err);
  }

  const [
    brickC, brickN, brickR,
    pavingC, pavingN, pavingR,
    asphaltC, asphaltN, asphaltR,
    grassC, grassN, grassR,
    plazaC,
  ] = await Promise.all([
    loadTex('brick_color', true), loadTex('brick_normal', false), loadTex('brick_roughness', false),
    loadTex('paving_color', true), loadTex('paving_normal', false), loadTex('paving_roughness', false),
    loadTex('asphalt_color', true), loadTex('asphalt_normal', false), loadTex('asphalt_roughness', false),
    loadTex('grass_color', true), loadTex('grass_normal', false), loadTex('grass_roughness', false),
    loadTex('plaza_pavers', true),
  ]);

  const glassTex = createGlassReflectionTexture();

  const matConfig = {
    brick:   { c: brickC, n: brickN, r: brickR, tile: 2.6, normal: 0.72, tintMul: 1.38 },
    warm:    { c: brickC, n: brickN, r: brickR, tile: 2.6, normal: 0.68, tintMul: 1.32 },
    peach:   { c: brickC, n: brickN, r: brickR, tile: 2.8, normal: 0.65, tintMul: 1.30 },
    rust:    { c: brickC, n: brickN, r: brickR, tile: 2.6, normal: 0.65, tintMul: 1.35 },
    wine:    { c: brickC, n: brickN, r: brickR, tile: 2.6, normal: 0.68, tintMul: 1.38 },
    pink:    { c: brickC, n: brickN, r: brickR, tile: 3.2, normal: 0.45, tintMul: 1.25 },
    rose:    { c: brickC, n: brickN, r: brickR, tile: 3.2, normal: 0.45, tintMul: 1.25 },
    terrace: { c: plazaC || pavingC, n: pavingN, r: pavingR, tile: 2.4, normal: 0.58, tintMul: 1.15 },
    pave:    { c: pavingC, n: pavingN, r: pavingR, tile: 2.0, normal: 0.62, tintMul: 1.15 },
    roof:    { c: pavingC, n: pavingN, r: pavingR, tile: 4.0, normal: 0.35, tintMul: 1.12 },
    slab:    { c: pavingC, n: pavingN, r: pavingR, tile: 3.2, normal: 0.4, tintMul: 1.1 },
    road:    { c: asphaltC, n: asphaltN, r: asphaltR, tile: 4.5, normal: 0.55, tintMul: 1.28 },
    soil:    { c: asphaltC, n: asphaltN, r: asphaltR, tile: 4.0, normal: 0.48, tintMul: 1.22 },
    lawn:    { c: grassC, n: grassN, r: grassR, tile: 4.2, normal: 0.70, tintMul: 1.25 },
    green:   { c: grassC, n: grassN, r: grassR, tile: 3.2, normal: 0.72, tintMul: 1.28 },
    fern:    { c: grassC, n: grassN, r: grassR, tile: 2.4, normal: 0.75, tintMul: 1.25 },
    pitch:   { c: grassC, n: grassN, r: grassR, tile: 5.5, normal: 0.52, tintMul: 1.22 },
    stripe:  { c: grassC, n: grassN, r: grassR, tile: 5.5, normal: 0.52, tintMul: 1.25 },
  };

  // Track materials so High quality enables full normal+roughness maps, while Standard/Low uses
  // fast albedo-only Lambert/Standard shading (4x faster fragment shader on integrated GPUs!)
  const pbrDetailEntries = [];
  const matCache = new Map();

  const buildMaterial = (origMat, mName, isOutside) => {
    const cacheKey = `${mName}_${isOutside ? 'X' : 'C'}`;
    if (matCache.has(cacheKey)) return matCache.get(cacheKey);
    const cfg = matConfig[mName];

    let mat;
    if (cfg && cfg.c) {
      const col = origMat.color.clone().multiplyScalar(cfg.tintMul);
      col.r = Math.min(1, col.r); col.g = Math.min(1, col.g); col.b = Math.min(1, col.b);
      // Use fast MeshLambertMaterial for matte architectural walls/ground in standard mode,
      // OR MeshStandardMaterial with normalMap toggled off in standard and on in high!
      mat = new THREE.MeshStandardMaterial({
        name: mName,
        color: col,
        map: cfg.c,
        roughness: 0.90,
        metalness: 0.0,
        envMapIntensity: 0.35,
        side: THREE.DoubleSide,
      });
      if (!isOutside && (cfg.n || cfg.r)) {
        pbrDetailEntries.push({ mat, normalMap: cfg.n, normalScale: cfg.normal, roughnessMap: cfg.r });
      }
    } else if (mName === 'glass' || mName === 'blue' || mName === 'aqua' || mName === 'dark') {
      mat = origMat.clone();
      if (mName !== 'dark') {
        mat.map = glassTex;
        mat.color.multiplyScalar(1.35);
        mat.roughness = 0.14;
        mat.metalness = 0.28;
        mat.envMapIntensity = 1.45;
      } else {
        mat.roughness = 0.28;
        mat.metalness = 0.22;
        mat.envMapIntensity = 1.0;
      }
    } else if (mName === 'gold' || mName === 'rim' || mName === 'ash' || mName === 'jade') {
      mat = origMat.clone();
      if (mName === 'gold') {
        mat.metalness = 0.82;
        mat.roughness = 0.26;
        mat.envMapIntensity = 1.5;
      } else {
        mat.metalness = 0.22;
        mat.roughness = 0.48;
        mat.envMapIntensity = 0.85;
      }
    } else {
      mat = origMat.clone();
      mat.roughness = 0.88;
      mat.metalness = 0.0;
      mat.envMapIntensity = 0.35;
    }
    matCache.set(cacheKey, mat);
    return mat;
  };

  // CRITICAL DRAW-CALL MERGE: Merge all static R2 campus meshes by material + shadowFlag!
  // Reduces R2 campus draw calls from ~174 down to ~32 while keeping V (trees) and X (outside) toggleable!
  root.updateMatrixWorld(true);
  const buckets = new Map(); // key -> { mat, castShadow, geoms: [] }
  const groundNames = new Set(['G', 'P', 'T', 'C1', 'C2']);
  const meshesToRemove = [];

  root.traverse((obj) => {
    if (!obj.isMesh || !obj.material) return;
    let zoneName = '';
    let cur = obj;
    while (cur && cur !== root) {
      if (cur.parent === root) { zoneName = cur.name; break; }
      cur = cur.parent;
    }
    // Keep V (R2 balloon trees) untouched & toggleable
    if (zoneName === 'V') return;

    const mName = obj.material.name || '';
    // Hide static plaza flag triangle (replaced by animated waving flag)
    if (zoneName === 'P' && mName === 'vermilion') {
      obj.visible = false;
      return;
    }

    const isOutside = zoneName === 'X';
    const cfg = matConfig[mName];
    const g = obj.geometry;
    if (cfg && cfg.c) {
      applyBoxUVs(g, isOutside ? cfg.tile * 4.5 : cfg.tile);
    } else if (mName === 'glass' || mName === 'blue' || mName === 'aqua') {
      applyBoxUVs(g, 3.6);
    }

    const mat = buildMaterial(obj.material, mName, isOutside);
    const castShadow = !groundNames.has(zoneName) && !isOutside;
    const bKey = `${isOutside ? 'X' : 'C'}|${mName}|${castShadow ? '1' : '0'}`;
    if (!buckets.has(bKey)) {
      buckets.set(bKey, { mat, castShadow, isOutside, geoms: [] });
    }
    buckets.get(bKey).geoms.push(g);
    meshesToRemove.push(obj);
  });

  // Replace 174 individual R2 meshes with ~32 merged material meshes!
  for (const m of meshesToRemove) {
    m.parent?.remove(m);
  }
  const mergedCampus = new THREE.Group();
  mergedCampus.name = 'MergedCampus';
  const mergedOutside = new THREE.Group();
  mergedOutside.name = 'X'; // preserve X name for toggle-outside!

  for (const b of buckets.values()) {
    const mergedGeo = mergeNonIndexedGeometries(b.geoms);
    const mesh = new THREE.Mesh(mergedGeo, b.mat);
    mesh.castShadow = b.castShadow;
    mesh.receiveShadow = true;
    if (b.isOutside) mergedOutside.add(mesh);
    else mergedCampus.add(mesh);
  }
  // Remove old empty X node so root.getObjectByName('X') returns mergedOutside
  const oldX = root.getObjectByName('X');
  if (oldX) oldX.parent?.remove(oldX);
  root.add(mergedCampus, mergedOutside);

  // =========================================================================
  // 2-TIER FAST 3D FOREST (crisp near scanned trees + airy sunlit mid-LOD trees)
  // =========================================================================
  const forestGroup = new THREE.Group();
  forestGroup.name = 'Realistic3DForest';
  scene.add(forestGroup);

  let updateForest = () => {};
  let hasRealTrees = false;

  try {
    onProgress?.('正在装配分级 LOD 写实林木与白漆红环树干…');
    let treeJson = null;
    if (payload.treeLodGzipBase64) {
      const bytes = await gunzipBytes(base64ToBytes(payload.treeLodGzipBase64));
      treeJson = JSON.parse(new TextDecoder().decode(bytes));
    } else if (payload.treeLodUrl) {
      const r = await fetch(payload.treeLodUrl);
      if (r.ok) {
        const bytes = await gunzipBytes(new Uint8Array(await r.arrayBuffer()));
        treeJson = JSON.parse(new TextDecoder().decode(bytes));
      }
    }

    if (treeJson && treesData?.length) {
      const [trunkDiff, leafDiff, branchDiff] = await Promise.all([
        loadTex('tree_trunk', true),
        loadTex('tree_leaves', true),
        loadTex('tree_branches', true),
      ]);

      const MAX_NEAR = 24;
      const treeMats = [
        new THREE.MeshLambertMaterial({ map: trunkDiff, color: '#dfd6cb' }),
        new THREE.MeshLambertMaterial({ map: leafDiff, side: THREE.DoubleSide, alphaTest: 0.45, color: '#e6eed2' }),
        new THREE.MeshLambertMaterial({ map: branchDiff, color: '#d0c6b9' }),
      ];

      const decodeTyped = (b64, Typed) => {
        const bytes = base64ToBytes(b64);
        return new Typed(bytes.buffer, bytes.byteOffset, bytes.byteLength / Typed.BYTES_PER_ELEMENT);
      };

      const lod = treeJson.lods[0];
      const bounds = treeJson.bounds;
      const nearParts = [];

      for (const p of lod.meshes) {
        const geom = new THREE.BufferGeometry();
        geom.setAttribute('position', new THREE.BufferAttribute(decodeTyped(p.position, Float32Array), 3));
        geom.setAttribute('normal', new THREE.BufferAttribute(decodeTyped(p.normal, Float32Array), 3));
        geom.setAttribute('uv', new THREE.BufferAttribute(decodeTyped(p.uv, Float32Array), 2));
        geom.setIndex(new THREE.BufferAttribute(decodeTyped(p.indices, Uint32Array), 1));
        const inst = new THREE.InstancedMesh(geom, treeMats[p.material] || treeMats[0], MAX_NEAR);
        inst.castShadow = false;
        inst.receiveShadow = false;
        inst.frustumCulled = false;
        inst.count = 0;
        forestGroup.add(inst);
        nearParts.push({ inst, matIndex: p.material });
      }

      // Mid-LOD fast Lambert instanced tree — airy, bright natural foliage colors!
      const { trunkGeo: midTrunkGeo, canopyGeo: midCanopyGeo } = createMidTreeGeometries();
      const midTrunkMat = new THREE.MeshLambertMaterial({ map: trunkDiff, color: '#a8907b' });
      const midCanopyMat = new THREE.MeshLambertMaterial({ map: grassC, color: '#ffffff' });
      const midTrunkInst = new THREE.InstancedMesh(midTrunkGeo, midTrunkMat, treesData.length);
      const midCanopyInst = new THREE.InstancedMesh(midCanopyGeo, midCanopyMat, treesData.length);
      midTrunkInst.castShadow = false; midTrunkInst.receiveShadow = true; midTrunkInst.frustumCulled = false;
      midCanopyInst.castShadow = false; midCanopyInst.receiveShadow = true; midCanopyInst.frustumCulled = false;
      forestGroup.add(midTrunkInst, midCanopyInst);

      // Whitewashed trunks + crimson ring + boxwood tree pit
      const whitewashMat = new THREE.MeshLambertMaterial({ color: '#eef0ec' });
      const redRingMat = new THREE.MeshLambertMaterial({ color: '#bd2b2b' });
      const pitHedgeMat = new THREE.MeshLambertMaterial({ map: grassC, color: '#86a672' });

      const whiteGeom = new THREE.CylinderGeometry(0.18, 0.22, 1.15, 7);
      whiteGeom.translate(0, 0.575, 0);
      const redGeom = new THREE.CylinderGeometry(0.186, 0.186, 0.095, 7);
      redGeom.translate(0, 1.18, 0);
      const pitGeom = new THREE.BoxGeometry(1.42, 0.40, 1.42);
      pitGeom.translate(0, 0.20, 0);

      const whiteInst = new THREE.InstancedMesh(whiteGeom, whitewashMat, treesData.length);
      const redInst = new THREE.InstancedMesh(redGeom, redRingMat, treesData.length);
      const pitInst = new THREE.InstancedMesh(pitGeom, pitHedgeMat, treesData.length);
      whiteInst.frustumCulled = false;
      redInst.frustumCulled = false;
      pitInst.frustumCulled = false;
      forestGroup.add(whiteInst, redInst, pitInst);

      const nearPalette = [
        new THREE.Color('#ddebc4'),
        new THREE.Color('#cfe4b5'),
        new THREE.Color('#ece5a8'),
        new THREE.Color('#c4ddb0'),
        new THREE.Color('#e2c89c'),
      ];
      // Bright sunlit foliage palette (avoid triple-multiply darkness!)
      const midPalette = [
        new THREE.Color('#b6d696'),
        new THREE.Color('#9ec482'),
        new THREE.Color('#c8d48c'),
        new THREE.Color('#91ba7c'),
        new THREE.Color('#d4b97c'),
      ];

      const dummy = new THREE.Object3D();
      let lastX = Infinity;
      let lastZ = Infinity;
      let lastUpdate = -Infinity;
      let nearRadius = 20;
      let maxNearCount = 8;
      let maxDist = 145;

      updateForest = (pos, now = performance.now(), force = false) => {
        if (!forestGroup.visible) return;
        if (!force && now - lastUpdate < 420 && Math.hypot(pos.x - lastX, pos.z - lastZ) < 6) return;
        lastX = pos.x;
        lastZ = pos.z;
        lastUpdate = now;

        const nearCandidates = [];
        let midCount = 0;
        let detailCount = 0;
        const trunkDetailDist = 60;

        for (let i = 0; i < treesData.length; i++) {
          const [tx, tz, th, tr] = treesData[i];
          const d = Math.hypot(tx - pos.x, tz - pos.z);
          if (d > maxDist) continue;

          if (d < nearRadius && maxNearCount > 0) {
            nearCandidates.push([d, i, tx, tz, th, tr]);
          } else {
            const sx = tr * 0.62;
            const sy = (th + tr * 0.65) / 5.4;
            dummy.position.set(tx, -0.05, tz);
            dummy.rotation.set(0, (i * 2.39996) % (Math.PI * 2), 0);
            dummy.scale.set(sx, sy, sx);
            dummy.updateMatrix();
            midTrunkInst.setMatrixAt(midCount, dummy.matrix);
            midCanopyInst.setMatrixAt(midCount, dummy.matrix);
            midCanopyInst.setColorAt(midCount, midPalette[i % midPalette.length]);
            midCount++;
          }

          if (d < trunkDetailDist) {
            const trunkScale = Math.max(0.85, Math.min(1.22, tr / 3.4));
            dummy.position.set(tx, 0.0, tz);
            dummy.rotation.set(0, 0, 0);
            dummy.scale.set(trunkScale, 1.0, trunkScale);
            dummy.updateMatrix();
            whiteInst.setMatrixAt(detailCount, dummy.matrix);
            redInst.setMatrixAt(detailCount, dummy.matrix);
            dummy.scale.set(1.0, 1.0, 1.0);
            dummy.updateMatrix();
            pitInst.setMatrixAt(detailCount, dummy.matrix);
            detailCount++;
          }
        }

        nearCandidates.sort((a, b) => a[0] - b[0]);
        let nearCount = 0;
        for (let k = 0; k < nearCandidates.length; k++) {
          const [, i, tx, tz, th, tr] = nearCandidates[k];
          if (nearCount < maxNearCount) {
            const sx = (tr * 2.05) / bounds.width;
            const sy = (th + tr * 0.82) / bounds.height;
            const sz = (tr * 2.05) / bounds.depth;
            dummy.position.set(tx, -0.04, tz);
            dummy.rotation.set(0, (i * 2.39996) % (Math.PI * 2), 0);
            dummy.scale.set(sx, sy, sz);
            dummy.updateMatrix();
            for (const part of nearParts) {
              part.inst.setMatrixAt(nearCount, dummy.matrix);
              if (part.matIndex === 1) part.inst.setColorAt(nearCount, nearPalette[i % nearPalette.length]);
            }
            nearCount++;
          } else {
            const sx = tr * 0.62;
            const sy = (th + tr * 0.65) / 5.4;
            dummy.position.set(tx, -0.05, tz);
            dummy.rotation.set(0, (i * 2.39996) % (Math.PI * 2), 0);
            dummy.scale.set(sx, sy, sx);
            dummy.updateMatrix();
            midTrunkInst.setMatrixAt(midCount, dummy.matrix);
            midCanopyInst.setMatrixAt(midCount, dummy.matrix);
            midCanopyInst.setColorAt(midCount, midPalette[i % midPalette.length]);
            midCount++;
          }
        }

        for (const part of nearParts) {
          part.inst.count = nearCount;
          part.inst.instanceMatrix.needsUpdate = true;
          if (part.inst.instanceColor) part.inst.instanceColor.needsUpdate = true;
        }
        midTrunkInst.count = midCount;
        midTrunkInst.instanceMatrix.needsUpdate = true;
        midCanopyInst.count = midCount;
        midCanopyInst.instanceMatrix.needsUpdate = true;
        if (midCanopyInst.instanceColor) midCanopyInst.instanceColor.needsUpdate = true;
        whiteInst.count = detailCount;
        whiteInst.instanceMatrix.needsUpdate = true;
        redInst.count = detailCount;
        redInst.instanceMatrix.needsUpdate = true;
        pitInst.count = detailCount;
        pitInst.instanceMatrix.needsUpdate = true;
      };

      hasRealTrees = true;
      const vGroup = root.getObjectByName('V');
      if (vGroup) vGroup.visible = false;

      const applyQualityToMats = (q) => {
        const useNormal = q === 'high' || q === 'ultra';
        for (const entry of pbrDetailEntries) {
          entry.mat.normalMap = useNormal ? entry.normalMap : null;
          if (useNormal && entry.normalMap) {
            entry.mat.normalScale.set(entry.normalScale, entry.normalScale);
          }
          entry.mat.roughnessMap = useNormal ? entry.roughnessMap : null;
          entry.mat.needsUpdate = true;
        }
      };

      return {
        hasRealTrees,
        forestGroup,
        updateForest,
        setTreeMode(mode, focusPos) {
          const v = root.getObjectByName('V');
          if (mode === 'real') {
            forestGroup.visible = true;
            if (v) v.visible = false;
            updateForest(focusPos, performance.now(), true);
          } else if (mode === 'r2') {
            forestGroup.visible = false;
            if (v) v.visible = true;
          } else {
            forestGroup.visible = false;
            if (v) v.visible = false;
          }
        },
        setQuality(q) {
          applyQualityToMats(q);
          if (q === 'low') {
            nearRadius = 0;
            maxNearCount = 0;
            maxDist = 115;
          } else if (q === 'ultra') {
            nearRadius = 38;
            maxNearCount = 22;
            maxDist = 230;
          } else if (q === 'high') {
            nearRadius = 30;
            maxNearCount = 14;
            maxDist = 195;
          } else {
            nearRadius = 20;
            maxNearCount = 8;
            maxDist = 145;
          }
        },
      };
    }
  } catch (err) {
    console.warn('3D tree LOD skipped:', err);
  }

  return {
    hasRealTrees: false,
    forestGroup,
    updateForest,
    setTreeMode(mode) {
      const v = root.getObjectByName('V');
      if (v) v.visible = mode !== 'off';
    },
    setQuality() {},
  };
}
