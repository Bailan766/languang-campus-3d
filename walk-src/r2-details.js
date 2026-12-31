import * as THREE from 'three';

// Authentic eye-level campus details modeled directly from ALL 82 real photos in D:\蓝光3d\照片实拍:
// Batch 1 (18 photos):
//   - Skybridge colorful bunting (573), blue "每天四问/人格自尊" signboards (581, 588),
//     giant red-bordered "三字经" mural (583), granite stone bollards (584, 586),
//     green wire-mesh sports fences + red "严禁翻越护栏" + orange "我运动我快乐" banners (578, 585, 587),
//     teal double doors + glass rain canopies (579), stainless bins & showcases, trimmed hedges.
// Batch 2 (64 new photos):
//   - Main Building facade golden 3D mottoes: "为学生终身发展和幸福人生奠基", "文化塑造思想", "教育改变命运" (1267)
//   - Main Building atrium: 4 giant festive red lanterns, glowing red LED ticker screen, red/gold pillar couplets (1267)
//   - Classroom & Main Building facade AC outdoor units (1217, 1229, 1267) via InstancedMesh
//   - Tree-lined Avenue: continuous colorful triangular bunting canopy + red banner "树文明新风 建文明校园",
//     zebra crosswalks, blue traffic cones, stone table & bench sets, red fire hydrants, "5" speed limit signs (1205, 1251, 1268, 1271)
//   - Teaching Wings: skybridge blue 3D lettering "蓝光第一 / 我们第一" (1259), rooftop gold lettering "中国名校" (1248),
//     ground-floor continuous blue educational header panels + crimson/gold vertical pillar couplets (1221, 1225, 1246, 1248),
//     stairwell vertical calligraphy ("披星戴月时书香盈耳 含英咀华学业必成", "山登绝顶我为峰 海到无边天作岸", "自强楼") (1221, 1229, 1246).

function makeCanvasTex(w, h, drawFn) {
  const c = document.createElement('canvas');
  c.width = w;
  c.height = h;
  const ctx = c.getContext('2d');
  drawFn(ctx, w, h);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.anisotropy = 4;
  return tex;
}

function createTransparentTextTexture(text, {
  width = 1024,
  height = 160,
  font = 'bold 84px "Microsoft YaHei", "SimHei", sans-serif',
  fill = '#e2b956',
  stroke = '#6b4910',
  strokeWidth = 5,
  vertical = false,
  letterSpacing = 12,
} = {}) {
  return makeCanvasTex(width, height, (ctx, w, h) => {
    ctx.clearRect(0, 0, w, h);
    ctx.font = font;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.lineJoin = 'round';
    ctx.fillStyle = fill;
    ctx.strokeStyle = stroke;
    ctx.lineWidth = strokeWidth;

    const chars = [...text];
    if (vertical) {
      const step = (h - 40) / Math.max(1, chars.length);
      chars.forEach((ch, idx) => {
        const cy = 20 + step * (idx + 0.5);
        if (strokeWidth > 0) ctx.strokeText(ch, w / 2, cy);
        ctx.fillText(ch, w / 2, cy);
      });
    } else {
      const totalSpan = w - 60;
      const step = totalSpan / Math.max(1, chars.length);
      chars.forEach((ch, idx) => {
        const cx = 30 + step * (idx + 0.5);
        if (strokeWidth > 0) ctx.strokeText(ch, cx, h / 2);
        ctx.fillText(ch, cx, h / 2);
      });
    }
  });
}

// Photo 1267: Main building entrance glowing red LED banner
function createLedBannerTexture() {
  return makeCanvasTex(1024, 96, (ctx, w, h) => {
    ctx.fillStyle = '#140b0c';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = '#3a2426';
    ctx.lineWidth = 6;
    ctx.strokeRect(3, 3, w - 6, h - 6);
    ctx.fillStyle = '#ff3629';
    ctx.shadowColor = '#ff2214';
    ctx.shadowBlur = 10;
    ctx.font = 'bold 40px "Microsoft YaHei", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('全面关爱学子成长 · 抓实日清提质量 · 名师示范展风采 · 蓝光中学欢迎您', w / 2, h / 2 + 2);
  });
}

// Photo 1221 & 1246: Ground-floor blue educational boards on teaching buildings
function createWingBlueBoardTexture(variant = 0) {
  const titles = ['中国梦战略思想', '社会主义核心价值观', '坚持党的教育方针', '争做“四有”好老师'];
  const subs = [
    ['国家富强 · 民族振兴 · 人民幸福', '人民有信仰  国家有力量'],
    ['富强 民主 文明 和谐 · 自由 平等 公正 法治', '爱国 敬业 诚信 友善'],
    ['立德树人 · 全面发展 · 办人民满意教育', '成功是奋斗出来的'],
    ['有理想信念 · 有道德情操 · 有扎实学识 · 有仁爱之心', '为学生终身发展奠基'],
  ];
  return makeCanvasTex(512, 220, (ctx, w, h) => {
    const g = ctx.createLinearGradient(0, 0, 0, h);
    g.addColorStop(0, '#1fa0df');
    g.addColorStop(0.75, '#7fd2f7');
    g.addColorStop(1, '#1273b5');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, w, h);

    ctx.fillStyle = '#0e5b96';
    ctx.fillRect(0, h - 38, w, 38);

    ctx.fillStyle = '#ffffff';
    ctx.font = 'bold 38px "Microsoft YaHei", sans-serif';
    ctx.textAlign = 'center';
    ctx.fillText(titles[variant % titles.length], w / 2, 58);

    ctx.fillStyle = '#0a3a5c';
    ctx.font = 'bold 21px "Microsoft YaHei", sans-serif';
    ctx.fillText(subs[variant % subs.length][0], w / 2, 126);

    ctx.fillStyle = '#fff5cc';
    ctx.font = 'bold 20px "Microsoft YaHei", sans-serif';
    ctx.fillText(subs[variant % subs.length][1], w / 2, h - 12);
  });
}

// Photo 1221 & 1246: Crimson vertical pillar couplets with gold calligraphy
function createPillarCoupletTexture(text) {
  return makeCanvasTex(96, 640, (ctx, w, h) => {
    ctx.fillStyle = '#b91f1d';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = '#f1cb6c';
    ctx.lineWidth = 6;
    ctx.strokeRect(5, 5, w - 10, h - 10);
    ctx.fillStyle = '#f8df88';
    ctx.font = 'bold 40px "KaiTi", "STKaiti", "Microsoft YaHei", serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const chars = [...text];
    const step = (h - 32) / Math.max(1, chars.length);
    chars.forEach((ch, i) => ctx.fillText(ch, w / 2, 18 + step * (i + 0.5)));
  });
}

// Photo 1271: Red campus avenue hanging banner
function createAvenueBannerTexture(text = '树文明新风   育时代新人   建文明校园') {
  return makeCanvasTex(1024, 128, (ctx, w, h) => {
    ctx.fillStyle = '#c82422';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = '#f2cc72';
    ctx.lineWidth = 5;
    ctx.strokeRect(6, 6, w - 12, h - 12);
    ctx.fillStyle = '#fff3c4';
    ctx.font = 'bold 50px "Microsoft YaHei", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(text, w / 2, h / 2 + 2);
  });
}

// Photo 581 & 588: Signature blue campus motto board ("每天四问" / "人格自尊...")
function createBlueMottoTexture(variant = 0) {
  return makeCanvasTex(512, 340, (ctx, w, h) => {
    const g = ctx.createLinearGradient(0, 0, 0, h);
    g.addColorStop(0, '#1e88c9');
    g.addColorStop(1, '#0d68a8');
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, w, h);

    ctx.fillStyle = '#e7f4fc';
    ctx.fillRect(0, 0, w, 66);
    ctx.fillStyle = '#0e72b5';
    ctx.fillRect(0, 62, w, 6);

    ctx.beginPath();
    ctx.arc(42, 33, 18, 0, Math.PI * 2);
    ctx.fillStyle = '#f2c230';
    ctx.fill();
    ctx.beginPath();
    ctx.arc(36, 33, 14, 0, Math.PI * 2);
    ctx.fillStyle = '#1577b8';
    ctx.fill();

    ctx.fillStyle = '#104970';
    ctx.font = 'bold 26px "Microsoft YaHei", sans-serif';
    ctx.fillText('蓝光中学', 72, 42);
    ctx.fillStyle = '#3b6d8c';
    ctx.font = 'bold 15px sans-serif';
    ctx.fillText(variant === 0 ? '每天四问' : 'LANGUANGZHONGXUE', 310, 40);

    ctx.fillStyle = '#ffffff';
    if (variant === 0) {
      ctx.font = 'bold 25px "Microsoft YaHei", sans-serif';
      const lines = [
        '○ 一问：我的身体有没有锻炼？',
        '○ 二问：我的学问有没有增长？',
        '○ 三问：我的特长有没有发展？',
        '○ 四问：我的品行有没有改进？',
      ];
      lines.forEach((line, idx) => ctx.fillText(line, 34, 122 + idx * 46));
      ctx.font = 'bold 17px sans-serif';
      ctx.fillStyle = '#ccebff';
      ctx.fillText('L A N G U A N G Z H O N G X U E', 90, 315);
    } else {
      ctx.font = 'bold 29px "Microsoft YaHei", sans-serif';
      ctx.fillText('○ 人格自尊，行为自律，', 40, 145);
      ctx.fillText('   学习自主，生活自理。', 40, 200);
      ctx.font = 'bold 22px "Microsoft YaHei", sans-serif';
      ctx.fillStyle = '#d9f0ff';
      ctx.fillText('崇德 · 尚学 · 笃行 · 致远', 110, 278);
    }
  });
}

// Photo 583 & 1239: Giant red-bordered "三字经" cultural wall mural
function createSanZiJingTexture() {
  return makeCanvasTex(768, 512, (ctx, w, h) => {
    ctx.fillStyle = '#c42e2d';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = '#f2c97d';
    ctx.lineWidth = 6;
    ctx.strokeRect(14, 14, w - 28, h - 28);
    ctx.strokeRect(28, 28, w - 56, h - 56);

    ctx.fillStyle = '#f6ecd7';
    ctx.fillRect(34, 34, w - 68, h - 68);

    const titles = ['三', '字', '经'];
    titles.forEach((ch, idx) => {
      const cy = 155 + idx * 102;
      ctx.beginPath();
      ctx.arc(w - 92, cy, 40, 0, Math.PI * 2);
      ctx.fillStyle = '#c62f2e';
      ctx.fill();
      ctx.strokeStyle = '#e8ba62';
      ctx.lineWidth = 3;
      ctx.stroke();
      ctx.fillStyle = '#fae5b4';
      ctx.font = 'bold 42px "KaiTi", "STKaiti", "Microsoft YaHei", serif';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText(ch, w - 92, cy + 2);
    });

    const cols = [
      '人之初性本善性相近习相远',
      '苟不教性乃迁教之道贵以专',
      '昔孟母择邻处子不学断机杼',
      '窦燕山有义方教五子名俱扬',
      '养不教父之过教不严师之惰',
      '子不学非所宜幼不学老何为',
      '玉不琢不成器人不学不知义',
      '为人子方少时亲师友习礼仪',
      '香九龄能温席孝于亲所当执',
      '融四岁能让梨弟于长宜先知',
      '首孝悌次见闻知某数识某文',
      '一而十十而百百而千千而万',
      '三才者天地人三光者日月星',
      '三纲者君臣义父子亲夫妇顺',
    ];
    ctx.fillStyle = '#261e1a';
    ctx.font = 'bold 21px "KaiTi", "STKaiti", "Microsoft YaHei", serif';
    cols.forEach((col, cIdx) => {
      const x = w - 165 - cIdx * 41;
      if (x < 56) return;
      for (let r = 0; r < col.length; r++) {
        ctx.fillText(col[r], x, 74 + r * 31);
      }
    });
  });
}

function createRedPlaqueTexture(text = '严禁翻越护栏') {
  return makeCanvasTex(320, 110, (ctx, w, h) => {
    ctx.fillStyle = '#b91f1e';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = '#ffffff';
    ctx.lineWidth = 5;
    ctx.strokeRect(7, 7, w - 14, h - 14);
    ctx.fillStyle = '#ffffff';
    ctx.font = 'bold 44px "Microsoft YaHei", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(text, w / 2, h / 2 + 2);
  });
}

function createSportBannerTexture(ch) {
  return makeCanvasTex(128, 160, (ctx, w, h) => {
    ctx.fillStyle = '#e59a38';
    ctx.fillRect(0, 0, w, h);
    ctx.strokeStyle = '#fff5dc';
    ctx.lineWidth = 6;
    ctx.strokeRect(8, 8, w - 16, h - 16);
    ctx.fillStyle = '#ffffff';
    ctx.font = 'bold 78px "Microsoft YaHei", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(ch, w / 2, h / 2 + 4);
  });
}

function createSpeedSignTexture() {
  return makeCanvasTex(160, 160, (ctx, w, h) => {
    ctx.clearRect(0, 0, w, h);
    ctx.beginPath();
    ctx.arc(80, 80, 72, 0, Math.PI * 2);
    ctx.fillStyle = '#ffffff';
    ctx.fill();
    ctx.lineWidth = 14;
    ctx.strokeStyle = '#d42622';
    ctx.stroke();
    ctx.fillStyle = '#1c242b';
    ctx.font = 'bold 84px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('5', 80, 84);
  });
}

function createWireMeshTexture(colorHex = '#23684a') {
  const c = document.createElement('canvas');
  c.width = 128;
  c.height = 128;
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, 128, 128);
  ctx.strokeStyle = colorHex;
  ctx.lineWidth = 4;
  for (let x = 0; x <= 128; x += 21.33) {
    ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, 128); ctx.stroke();
  }
  for (let y = 0; y <= 128; y += 21.33) {
    ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(128, y); ctx.stroke();
  }
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
  return tex;
}

export function buildR2CampusDetails(scene, worldMeta) {
  const group = new THREE.Group();
  group.name = 'R2RealPhotoDetails';
  scene.add(group);

  const { pxToWorld } = worldMeta;
  const s = worldMeta.uniformScale;

  const p3 = (px, h, pz) => {
    const [wx, wz] = pxToWorld(px, pz);
    return new THREE.Vector3(wx, h * s, wz);
  };

  // Shared materials
  const steelMat = new THREE.MeshStandardMaterial({ color: '#cfd6da', metalness: 0.78, roughness: 0.25 });
  const graniteMat = new THREE.MeshStandardMaterial({ color: '#a8aaa6', roughness: 0.78 });
  const hedgeMat = new THREE.MeshStandardMaterial({ color: '#456339', roughness: 0.92 });
  const darkHedgeMat = new THREE.MeshStandardMaterial({ color: '#583d41', roughness: 0.92 });
  const tealDoorMat = new THREE.MeshStandardMaterial({ color: '#1b5369', roughness: 0.42, metalness: 0.25 });
  const brassMat = new THREE.MeshStandardMaterial({ color: '#c89b46', metalness: 0.82, roughness: 0.28 });
  const lanternMat = new THREE.MeshStandardMaterial({
    color: '#c92320',
    emissive: new THREE.Color('#ff4a26'),
    emissiveIntensity: 0.18,
    roughness: 0.48,
  });
  const glassCanopyMat = new THREE.MeshStandardMaterial({
    color: '#d2e9f5',
    transparent: true,
    opacity: 0.48,
    roughness: 0.12,
    metalness: 0.18,
    side: THREE.DoubleSide,
  });
  const woodMat = new THREE.MeshStandardMaterial({ color: '#8f5a38', roughness: 0.76 });
  const castIronMat = new THREE.MeshStandardMaterial({ color: '#2b343a', metalness: 0.65, roughness: 0.45 });
  const acBodyMat = new THREE.MeshStandardMaterial({ color: '#e6e8e6', roughness: 0.55, metalness: 0.12 });
  const acFanMat = new THREE.MeshStandardMaterial({ color: '#394248', roughness: 0.75 });
  const coneBlueMat = new THREE.MeshStandardMaterial({ color: '#1b76bd', roughness: 0.42 });
  const hydrantRedMat = new THREE.MeshStandardMaterial({ color: '#be2622', roughness: 0.4, metalness: 0.35 });
  const duskGlowMat = new THREE.MeshStandardMaterial({
    color: '#fff6de',
    emissive: new THREE.Color('#ffbe64'),
    emissiveIntensity: 0.06,
    roughness: 0.25,
  });

  const addBox = (mat, l, r, b, f, y0, y1, shadow = true) => {
    const [x0, z0] = pxToWorld(l, b);
    const [x1, z1] = pxToWorld(r, f);
    const w = Math.abs(x1 - x0);
    const d = Math.abs(z1 - z0);
    const h = (y1 - y0) * s;
    const m = new THREE.Mesh(new THREE.BoxGeometry(w, h, d), mat);
    m.position.set((x0 + x1) / 2, (y0 + y1) * 0.5 * s, (z0 + z1) / 2);
    m.castShadow = shadow;
    m.receiveShadow = true;
    group.add(m);
    return m;
  };

  const addSignPlane = (tex, px, yRaw, pz, wM, hM, yawDeg = 0, emissive = false) => {
    const mat = new THREE.MeshStandardMaterial({
      map: tex,
      transparent: true,
      alphaTest: 0.08,
      roughness: emissive ? 0.35 : 0.42,
      metalness: emissive ? 0.0 : 0.28,
      emissive: emissive ? new THREE.Color('#ff3526') : new THREE.Color('#000000'),
      emissiveMap: emissive ? tex : null,
      emissiveIntensity: emissive ? 0.95 : 0,
      side: THREE.DoubleSide,
    });
    const [wx, wz] = pxToWorld(px, pz);
    const m = new THREE.Mesh(new THREE.PlaneGeometry(wM, hM), mat);
    m.position.set(wx, yRaw * s, wz);
    m.rotation.y = THREE.MathUtils.degToRad(yawDeg);
    group.add(m);
    return m;
  };

  // =========================================================================
  // 1. 主楼实拍地标细节 (Photo 1267_1.jpg)
  //    - 玻璃幕墙上方金色立体校训「为学生终身发展和幸福人生奠基」
  //    - 左右两翼墙面金色大字「文化塑造思想」「教育改变命运」
  //    - 入口玻璃雨棚下 4 盏大红灯笼 + 发光红色 LED 屏 + 两侧对联
  // =========================================================================
  addSignPlane(
    createTransparentTextTexture('为学生终身发展和幸福人生奠基', {
      width: 1400, height: 150, font: 'bold 86px "Microsoft YaHei", sans-serif', fill: '#e8c05b', stroke: '#5e3d09', strokeWidth: 7,
    }),
    781.5, 25.85, 663.2, 23.0, 2.35, 0
  );
  addSignPlane(
    createTransparentTextTexture('文化塑造思想', {
      width: 960, height: 140, font: 'bold 92px "KaiTi", "Microsoft YaHei", serif', fill: '#e8c15d', stroke: '#5c3b0a', strokeWidth: 7,
    }),
    689, 13.05, 655.65, 21.5, 2.6, 0
  );
  addSignPlane(
    createTransparentTextTexture('教育改变命运', {
      width: 960, height: 140, font: 'bold 92px "KaiTi", "Microsoft YaHei", serif', fill: '#e8c15d', stroke: '#5c3b0a', strokeWidth: 7,
    }),
    874, 13.05, 655.65, 21.5, 2.6, 0
  );

  // Glowing red LED electronic banner over Main Building entrance (Photo 1267)
  addSignPlane(createLedBannerTexture(), 781.5, 4.18, 665.2, 16.2, 1.12, 0, true);

  // 4 festive large red lanterns hanging beneath the Main Building entrance glass canopy (Photo 1267)
  const lanternGeo = new THREE.SphereGeometry(0.62, 14, 10);
  const lanternCapGeo = new THREE.CylinderGeometry(0.28, 0.28, 0.16, 12);
  for (const lxPx of [760, 774.5, 788.5, 803]) {
    const pos = p3(lxPx, 3.85, 666.0);
    const body = new THREE.Mesh(lanternGeo, lanternMat);
    body.position.copy(pos);
    body.scale.set(1.18, 0.82, 1.18);
    body.castShadow = true;
    const topCap = new THREE.Mesh(lanternCapGeo, brassMat);
    topCap.position.set(pos.x, pos.y + 0.52, pos.z);
    const botCap = new THREE.Mesh(lanternCapGeo, brassMat);
    botCap.position.set(pos.x, pos.y - 0.52, pos.z);
    const tassel = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.03, 0.55, 8), lanternMat);
    tassel.position.set(pos.x, pos.y - 0.85, pos.z);
    group.add(body, topCap, botCap, tassel);
  }

  // Main Building entrance vertical couplets on the two front columns (Photo 1267)
  const mainCoupletL = createPillarCoupletTexture('齐心协力共育英才谱新篇');
  const mainCoupletR = createPillarCoupletTexture('立德树人桃李芬芳耀蓝光');
  addSignPlane(mainCoupletL, 746.5, 2.75, 664.4, 0.52, 3.6, 0);
  addSignPlane(mainCoupletR, 816.5, 2.75, 664.4, 0.52, 3.6, 0);

  // =========================================================================
  // 2. 教学楼实拍特色：蓝光第一/我们第一、中国名校、一层蓝底展板、柱面对联与竖排校训
  //    (Photos 1221, 1225, 1229, 1246, 1248, 1259)
  // =========================================================================
  // Skybridge bold blue lettering "蓝光第一" (3F) & "我们第一" (2F) (Photo 1259)
  const texLG1 = createTransparentTextTexture('蓝光第一', {
    width: 640, height: 150, font: 'bold 104px "Microsoft YaHei", sans-serif', fill: '#4c8ec2', stroke: '#1c4060', strokeWidth: 6,
  });
  const texWM1 = createTransparentTextTexture('我们第一', {
    width: 640, height: 150, font: 'bold 104px "Microsoft YaHei", sans-serif', fill: '#4c8ec2', stroke: '#1c4060', strokeWidth: 6,
  });
  // East & West skybridge south faces
  addSignPlane(texLG1, 952, 8.2, 646.5, 10.5, 2.0, 0);
  addSignPlane(texWM1, 952, 4.35, 646.5, 10.5, 2.0, 0);
  addSignPlane(texLG1, 617.5, 8.2, 646.5, 10.5, 2.0, 0);
  addSignPlane(texWM1, 617.5, 4.35, 646.5, 10.5, 2.0, 0);

  // Rooftop gold 3D lettering "中国名校" on East & West Wing south blocks (Photo 1248)
  const texZGMX = createTransparentTextTexture('中国名校', {
    width: 900, height: 180, font: 'bold 124px "Microsoft YaHei", sans-serif', fill: '#dfc16c', stroke: '#6c5319', strokeWidth: 7,
  });
  addSignPlane(texZGMX, 1112, 17.0, 799.2, 24.0, 3.2, 0);
  addSignPlane(texZGMX, 457, 17.0, 788.2, 24.0, 3.2, 0);

  // Stairwell vertical calligraphy & building names (Photos 1221, 1229, 1246)
  addSignPlane(
    createTransparentTextTexture('披星戴月时书香盈耳', {
      width: 140, height: 900, font: 'bold 74px "KaiTi", "STKaiti", serif', fill: '#dce5eb', stroke: '#3a4a54', strokeWidth: 5, vertical: true,
    }),
    1042, 9.6, 800.4, 1.35, 9.2, 0
  );
  addSignPlane(
    createTransparentTextTexture('含英咀华学业必成', {
      width: 140, height: 820, font: 'bold 74px "KaiTi", "STKaiti", serif', fill: '#dce5eb', stroke: '#3a4a54', strokeWidth: 5, vertical: true,
    }),
    1035, 9.6, 800.4, 1.35, 8.2, 0
  );
  addSignPlane(
    createTransparentTextTexture('山登绝顶我为峰', {
      width: 140, height: 760, font: 'bold 78px "KaiTi", "STKaiti", serif', fill: '#94bdd9', stroke: '#294961', strokeWidth: 5, vertical: true,
    }),
    514, 9.5, 789.4, 1.5, 8.6, 0
  );
  addSignPlane(
    createTransparentTextTexture('自强楼', {
      width: 160, height: 480, font: 'bold 104px "Microsoft YaHei", sans-serif', fill: '#2669a3', stroke: '#0f304d', strokeWidth: 6, vertical: true,
    }),
    976.5, 11.2, 616, 1.8, 5.2, -90
  );

  // Ground-floor blue educational boards & red/gold pillar couplets on ES, EM, WS, WM (Photos 1221, 1225, 1246, 1248)
  const wingBoardMats = [0, 1, 2, 3].map((v) => new THREE.MeshStandardMaterial({
    map: createWingBlueBoardTexture(v), roughness: 0.38, side: THREE.DoubleSide,
  }));
  const coupletTexts = [
    '天下大事必作于细天下难事必作于易',
    '长风破浪会有时直挂云帆济沧海',
    '十年磨剑只为今朝一朝出鞘必鸣惊',
    '志存高远勤奋笃学追求卓越永争第一',
  ];
  const coupletMats = coupletTexts.map((t) => new THREE.MeshStandardMaterial({
    map: createPillarCoupletTexture(t), roughness: 0.45, side: THREE.DoubleSide,
  }));

  const decorateWingGroundFloor = (lPx, rPx, fPx, bays) => {
    const spanPx = rPx - lPx;
    const stepPx = spanPx / bays;
    for (let i = 0; i < bays; i++) {
      const cxPx = lPx + stepPx * (i + 0.5);
      const [wx, wz] = pxToWorld(cxPx, fPx + 0.45);
      const boardW = stepPx * worldMeta.mPerPx * 0.86;
      const board = new THREE.Mesh(new THREE.PlaneGeometry(boardW, 1.28), wingBoardMats[i % wingBoardMats.length]);
      board.position.set(wx, 3.05 * s, wz);
      group.add(board);

      // Pillar couplet on column left of each bay
      if (i > 0 && i < bays) {
        const pxCol = lPx + stepPx * i;
        const [cx, cz] = pxToWorld(pxCol, fPx + 0.55);
        const coup = new THREE.Mesh(new THREE.PlaneGeometry(0.42, 2.85), coupletMats[i % coupletMats.length]);
        coup.position.set(cx, 1.85 * s, cz);
        group.add(coup);
      }
    }
  };
  decorateWingGroundFloor(1037, 1187, 800, 7); // ES
  decorateWingGroundFloor(977, 1075, 764, 5);  // EM
  decorateWingGroundFloor(382, 532, 789, 7);   // WS
  decorateWingGroundFloor(500, 597, 754, 5);   // WM

  // =========================================================================
  // 3. 外墙空调外机批量实例 (Photos 1217, 1229, 1267)
  // =========================================================================
  const acSpots = [];
  // Main building A1 & A2 south facade windows (floors 1..5)
  for (const [l, r, west] of [[638, 736, true], [827, 925, false]]) {
    const x0 = l + (west ? 10 : 2), x1 = r - (west ? 2 : 10);
    for (let fl = 1; fl <= 5; fl++) {
      const y = (fl + 0.16) * (22.2 / 6);
      for (let j = 0; j < 8; j += 2) {
        const x = x0 + ((x1 - x0) / 8) * (j + 0.5);
        acSpots.push([x, y, 655.7, 0]);
      }
    }
  }
  // East & West wing south & north walls
  for (const [l, r, f] of [[1037, 1187, 800.6], [382, 532, 789.6]]) {
    for (let fl = 1; fl <= 3; fl++) {
      const y = fl * 3.85 + 0.65;
      for (let x = l + 14; x < r - 10; x += 26) {
        acSpots.push([x, y, f, 0]);
      }
    }
  }
  const acBoxGeo = new THREE.BoxGeometry(0.82, 0.56, 0.34);
  const acFanGeo = new THREE.CylinderGeometry(0.20, 0.20, 0.04, 12);
  acFanGeo.rotateX(Math.PI / 2);
  const acBodyInst = new THREE.InstancedMesh(acBoxGeo, acBodyMat, acSpots.length);
  const acFanInst = new THREE.InstancedMesh(acFanGeo, acFanMat, acSpots.length);
  acBodyInst.castShadow = true;
  const bDummy = new THREE.Object3D();
  acSpots.forEach(([px, yRaw, pz, yawDeg], i) => {
    const pt = p3(px, yRaw, pz);
    bDummy.position.copy(pt);
    bDummy.rotation.set(0, THREE.MathUtils.degToRad(yawDeg), 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    acBodyInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.set(pt.x - 0.12, pt.y, pt.z + 0.18);
    bDummy.updateMatrix();
    acFanInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(acBodyInst, acFanInst);

  // =========================================================================
  // 4. 转角连廊 & 林荫大道全段彩色挂旗天幕 + 红横幅 (Photos 573, 1205, 1251, 1258, 1260, 1271)
  // =========================================================================
  const buntingColors = ['#e63946', '#f4a261', '#f6d55c', '#2a9d8f', '#219ebc', '#ff6b9d', '#7b61ff'];
  const buntingFlags = [];
  const flagTriGeom = new THREE.BufferGeometry();
  flagTriGeom.setAttribute('position', new THREE.BufferAttribute(new Float32Array([
    -0.24, 0, 0,
     0.24, 0, 0,
     0.00, -0.60, 0,
  ]), 3));
  flagTriGeom.computeVertexNormals();

  const buntingMat = new THREE.MeshStandardMaterial({
    color: '#ffffff',
    roughness: 0.65,
    side: THREE.DoubleSide,
  });
  const ropeMat = new THREE.MeshBasicMaterial({ color: '#d7e0e6' });

  const buntingRopePoints = [];

  const addBuntingSpan = (x0Px, x1Px, z0Px, z1Px, yRaw, rows, flagsPerRow, alongZ = false) => {
    const yTop = yRaw * s;
    for (let r = 0; r < rows; r++) {
      const frac = (r + 0.5) / rows;
      const a = alongZ
        ? p3(x0Px + (x1Px - x0Px) * frac, yRaw, z0Px)
        : p3(x0Px, yRaw, z0Px + (z1Px - z0Px) * frac);
      const b = alongZ
        ? p3(x0Px + (x1Px - x0Px) * frac, yRaw, z1Px)
        : p3(x1Px, yRaw, z0Px + (z1Px - z0Px) * frac);

      buntingRopePoints.push(a.x, a.y, a.z, b.x, b.y, b.z);

      for (let i = 0; i < flagsPerRow; i++) {
        const t = (i + 0.5) / flagsPerRow;
        const pos = new THREE.Vector3().lerpVectors(a, b, t);
        pos.y = yTop - Math.sin(t * Math.PI) * 0.34;
        const yaw = Math.atan2(b.x - a.x, b.z - a.z) + Math.PI / 2;
        buntingFlags.push({
          pos,
          yaw,
          phase: r * 1.1 + i * 0.45,
          color: new THREE.Color(buntingColors[(r * 3 + i) % buntingColors.length]),
        });
      }
    }
  };

  // Under East & West skybridges (Photos 573, 1258, 1259)
  addBuntingSpan(597, 638, 634, 646, 3.55, 5, 16, false);
  addBuntingSpan(925, 979, 634, 646, 3.55, 5, 16, false);
  addBuntingSpan(585, 597, 646, 712, 3.55, 4, 16, true);
  addBuntingSpan(979, 991, 646, 722, 3.55, 4, 16, true);
  // Across the East & West Wing approach roads (Photo 1258)
  addBuntingSpan(604, 634, 660, 718, 4.7, 6, 10, false);
  addBuntingSpan(930, 962, 660, 718, 4.7, 6, 10, false);
  // Along the Tree-lined Avenue from Southeast Gate toward Plaza Sculpture (Photos 1205, 1251, 1260, 1271)
  for (let xPx = 835; xPx <= 1415; xPx += 28) {
    addBuntingSpan(xPx, xPx, 1076, 1136, 5.2, 1, 14, true);
  }
  for (let xPx = 240; xPx <= 740; xPx += 36) {
    addBuntingSpan(xPx, xPx, 1076, 1136, 5.2, 1, 12, true);
  }

  const ropeGeo = new THREE.BufferGeometry();
  ropeGeo.setAttribute('position', new THREE.Float32BufferAttribute(buntingRopePoints, 3));
  group.add(new THREE.LineSegments(ropeGeo, ropeMat));

  const buntingInst = new THREE.InstancedMesh(flagTriGeom, buntingMat, buntingFlags.length);
  buntingInst.castShadow = false;
  buntingFlags.forEach((f, idx) => {
    bDummy.position.copy(f.pos);
    // Bake gentle natural breeze angle once — eliminates 680 JS matrix builds + GPU upload every frame!
    bDummy.rotation.set(Math.sin(f.phase) * 0.14, f.yaw, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    buntingInst.setMatrixAt(idx, bDummy.matrix);
    buntingInst.setColorAt(idx, f.color);
  });
  buntingInst.instanceMatrix.needsUpdate = true;
  if (buntingInst.instanceColor) buntingInst.instanceColor.needsUpdate = true;
  group.add(buntingInst);

  // Red hanging banners across the Tree-lined Avenue (Photo 1271)
  const avenueBannerTex = createAvenueBannerTexture('树文明新风   育时代新人   建文明校园');
  addSignPlane(avenueBannerTex, 965, 5.35, 1106, 13.5, 1.35, 90);
  addSignPlane(avenueBannerTex, 1245, 5.35, 1106, 13.5, 1.35, 90);

  // =========================================================================
  // 5. 林荫大道实拍路面标线（白色斑马线）、蓝色锥桶、石桌石凳、红消防栓与限速 5 牌 (Photos 1205, 1251, 1268, 1271)
  // =========================================================================
  const whiteLineMat = new THREE.MeshStandardMaterial({ color: '#ecefe8', roughness: 0.85 });
  // Zebra crosswalks batched into ONE InstancedMesh (saves 27 draw calls)
  const zebraCoords = [];
  for (const cxPx of [860, 1020, 1190, 1390]) {
    for (let z = 1091; z <= 1121; z += 4.8) zebraCoords.push([cxPx, z]);
  }
  const zebraGeo = new THREE.BoxGeometry(10 * worldMeta.mPerPx, 0.02, 2.2 * worldMeta.mPerPx);
  const zebraInst = new THREE.InstancedMesh(zebraGeo, whiteLineMat, zebraCoords.length);
  zebraInst.receiveShadow = true;
  zebraCoords.forEach(([px, pz], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    bDummy.position.set(wx, 0.136 * s, wz);
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    zebraInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(zebraInst);

  // Blue traffic cones along the avenue center/curbs (Photo 1271)
  const coneGeo = new THREE.ConeGeometry(0.18, 0.68, 10);
  const coneSpots = [
    [985, 1100], [985, 1112], [1048, 1098], [1048, 1114],
    [1108, 1100], [1108, 1112], [1425, 1088], [1425, 1124],
  ];
  const coneInst = new THREE.InstancedMesh(coneGeo, coneBlueMat, coneSpots.length);
  coneInst.castShadow = true;
  coneSpots.forEach(([px, pz], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    bDummy.position.set(wx, 0.45, wz);
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    coneInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(coneInst);

  // Stone table & bench sets batched into 3 InstancedMeshes (saves ~90 draw calls!)
  const tableCoords = [];
  for (const xPx of [880, 960, 1080, 1160, 1280, 1360]) {
    tableCoords.push([xPx, 1078], [xPx, 1134]);
  }
  const stTopInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.5, 0.12, 0.92), graniteMat, tableCoords.length);
  const stSeatInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.35, 0.10, 0.36), graniteMat, tableCoords.length * 2);
  const stLegInst = new THREE.InstancedMesh(new THREE.BoxGeometry(0.16, 0.66, 0.52), graniteMat, tableCoords.length * 2);
  let stSeatI = 0;
  let stLegI = 0;
  tableCoords.forEach(([px, pz], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    const y0 = 0.11 * s;
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.position.set(wx, y0 + 0.72, wz); bDummy.updateMatrix(); stTopInst.setMatrixAt(i, bDummy.matrix);
    for (const sz of [-0.74, 0.74]) {
      bDummy.position.set(wx, y0 + 0.44, wz + sz); bDummy.updateMatrix(); stSeatInst.setMatrixAt(stSeatI++, bDummy.matrix);
    }
    for (const lx of [-0.46, 0.46]) {
      bDummy.position.set(wx + lx, y0 + 0.33, wz); bDummy.updateMatrix(); stLegInst.setMatrixAt(stLegI++, bDummy.matrix);
    }
  });
  group.add(stTopInst, stSeatInst, stLegInst);

  // Red fire hydrants (Photo 1268 & 1271) & Speed limit "5" signs (Photo 1271)
  const hydGeo = new THREE.CylinderGeometry(0.11, 0.13, 0.68, 10);
  const speedTex = createSpeedSignTexture();
  for (const [px, pz] of [[850, 1082], [1030, 1130], [1220, 1082], [1400, 1130]]) {
    const [wx, wz] = pxToWorld(px, pz);
    const h = new THREE.Mesh(hydGeo, hydrantRedMat);
    h.position.set(wx, 0.42, wz);
    h.castShadow = true;
    group.add(h);
  }
  for (const [px, pz, yaw] of [[950, 1084, 90], [1180, 1128, -90], [1430, 1084, 90]]) {
    const [wx, wz] = pxToWorld(px, pz);
    const post = new THREE.Mesh(new THREE.CylinderGeometry(0.035, 0.035, 2.6, 8), steelMat);
    post.position.set(wx, 1.35, wz);
    group.add(post);
    addSignPlane(speedTex, px, 2.35, pz, 0.62, 0.62, yaw);
  }

  // =========================================================================
  // 6. 蓝光中学立式蓝底不锈钢标语牌 (Photos 581, 588, 1223, 1259)
  // =========================================================================
  const mottoMat0 = new THREE.MeshStandardMaterial({ map: createBlueMottoTexture(0), roughness: 0.35 });
  const mottoMat1 = new THREE.MeshStandardMaterial({ map: createBlueMottoTexture(1), roughness: 0.35 });

  const addCampusSignboard = (px, pz, yawDeg, variant = 0) => {
    const holder = new THREE.Group();
    const [wx, wz] = pxToWorld(px, pz);
    holder.position.set(wx, 0.08 * s, wz);
    holder.rotation.y = THREE.MathUtils.degToRad(yawDeg);

    const legGeo = new THREE.CylinderGeometry(0.04, 0.04, 2.25, 10);
    for (const sx of [-0.72, 0.72]) {
      const leg = new THREE.Mesh(legGeo, steelMat);
      leg.position.set(sx, 1.12, 0);
      leg.castShadow = true;
      holder.add(leg);
    }
    const bar = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 1.62, 10), steelMat);
    bar.rotation.z = Math.PI / 2;
    bar.position.set(0, 1.05, 0);
    holder.add(bar);

    const panel = new THREE.Mesh(new THREE.BoxGeometry(1.56, 1.04, 0.06), [
      steelMat, steelMat, steelMat, steelMat,
      variant === 0 ? mottoMat0 : mottoMat1,
      variant === 0 ? mottoMat1 : mottoMat0,
    ]);
    panel.position.set(0, 1.68, 0);
    panel.castShadow = true;
    holder.add(panel);
    group.add(holder);
  };

  addCampusSignboard(634, 738, 90, 0);
  addCampusSignboard(930, 738, -90, 1);
  addCampusSignboard(955, 610, -90, 0);
  addCampusSignboard(605, 575, 90, 1);
  addCampusSignboard(1182, 520, -90, 1);
  addCampusSignboard(1182, 340, -90, 0);
  addCampusSignboard(875, 1068, 0, 0);
  addCampusSignboard(1310, 895, 0, 1);

  // =========================================================================
  // 7. 教学楼山墙巨幅《三字经》红框文化墙 (Photos 583, 1233, 1238, 1239)
  // =========================================================================
  const szjMat = new THREE.MeshStandardMaterial({ map: createSanZiJingTexture(), roughness: 0.75 });
  const addMural = (px, yCenter, pz, wM, hM, yawDeg) => {
    const [wx, wz] = pxToWorld(px, pz);
    const mesh = new THREE.Mesh(new THREE.PlaneGeometry(wM, hM), szjMat);
    mesh.position.set(wx, yCenter * s, wz);
    mesh.rotation.y = THREE.MathUtils.degToRad(yawDeg);
    mesh.receiveShadow = true;
    group.add(mesh);
  };
  addMural(597.5, 5.6, 734, 7.6, 5.0, 90);
  addMural(976.5, 5.6, 744, 7.6, 5.0, -90);

  // =========================================================================
  // 8. 道路石球阻车墩 (Photos 584, 586, 1258) & 不锈钢垃圾桶 & 绿篱 & 长椅 & 宣传栏
  // =========================================================================
  const bollardSphereGeo = new THREE.SphereGeometry(0.28, 12, 10);
  const bollardBaseGeo = new THREE.CylinderGeometry(0.24, 0.29, 0.14, 12);
  const bollardPoints = [
    [608, 705], [617, 705], [626, 705],
    [937, 705], [946, 705], [955, 705],
    [611, 1062], [617, 1062], [623, 1062],
    [940, 1062], [946, 1062], [952, 1062],
    [1204, 882], [1210, 882], [1216, 882],
    [1446, 1072], [1446, 1086], [1446, 1126], [1446, 1140],
  ];
  const bolSphereInst = new THREE.InstancedMesh(bollardSphereGeo, graniteMat, bollardPoints.length);
  const bolBaseInst = new THREE.InstancedMesh(bollardBaseGeo, graniteMat, bollardPoints.length);
  bolSphereInst.castShadow = true; bolSphereInst.receiveShadow = true;
  bolBaseInst.receiveShadow = true;
  bollardPoints.forEach(([px, pz], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    bDummy.position.set(wx, 0.38, wz);
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    bolSphereInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.set(wx, 0.13, wz);
    bDummy.updateMatrix();
    bolBaseInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(bolSphereInst, bolBaseInst);

  const binGeo = new THREE.CylinderGeometry(0.22, 0.20, 0.82, 12);
  const binCoords = [
    [648, 760], [648, 880], [648, 1000],
    [918, 760], [918, 880], [918, 1000],
    [630, 665], [932, 665], [506, 435], [1188, 600],
    [1188, 440], [1260, 892], [1410, 892], [720, 1082], [860, 1082],
  ];
  const binInst = new THREE.InstancedMesh(binGeo, steelMat, binCoords.length);
  binInst.castShadow = true;
  binCoords.forEach(([px, pz], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    bDummy.position.set(wx, 0.48, wz);
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1.25, 1, 0.85);
    bDummy.updateMatrix();
    binInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(binInst);

  const hedgeRuns = [
    [648, 653, 705, 1045, false],
    [916, 921, 705, 1045, false],
    [1184, 1189, 160, 745, true],
    [1245, 1505, 864, 869, true],
    [380, 595, 890, 895, false],
    [970, 1185, 890, 895, false],
    [378, 595, 430, 435, false],
  ];
  for (const [l, r, b, f, isRedLeaf] of hedgeRuns) {
    addBox(graniteMat, l - 0.5, r + 0.5, b - 0.5, f + 0.5, 0.05, 0.24, false);
    addBox(isRedLeaf ? darkHedgeMat : hedgeMat, l, r, b, f, 0.22, 0.92, true);
  }

  // Park benches batched into 3 InstancedMeshes (saves ~60 draw calls!)
  const benchList = [];
  for (const pz of [730, 800, 870, 940, 1010]) {
    benchList.push([662, pz, 90], [906, pz, -90]);
  }
  for (const pz of [210, 265, 320]) {
    benchList.push([774, pz, 90], [804, pz, -90]);
  }
  const bSeatInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.75, 0.08, 0.46), woodMat, benchList.length);
  const bBackInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.75, 0.36, 0.07), woodMat, benchList.length);
  const bLegInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.48, 0.44, 0.40), castIronMat, benchList.length);
  benchList.forEach(([px, pz, yawDeg], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    const y0 = 0.11 * s;
    const rad = THREE.MathUtils.degToRad(yawDeg);
    bDummy.scale.set(1, 1, 1);
    bDummy.rotation.set(0, rad, 0);
    bDummy.position.set(wx, y0 + 0.44, wz); bDummy.updateMatrix(); bSeatInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.set(wx, y0 + 0.22, wz); bDummy.updateMatrix(); bLegInst.setMatrixAt(i, bDummy.matrix);
    const ox = -Math.sin(rad) * 0.20;
    const oz = -Math.cos(rad) * 0.20;
    bDummy.position.set(wx + ox, y0 + 0.72, wz + oz); bDummy.updateMatrix(); bBackInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(bSeatInst, bBackInst, bLegInst);

  const addShowcase = (px, pz, yawDeg) => {
    const g = new THREE.Group();
    const [wx, wz] = pxToWorld(px, pz);
    g.position.set(wx, 0.10 * s, wz);
    g.rotation.y = THREE.MathUtils.degToRad(yawDeg);
    for (const sx of [-1.25, 1.25]) {
      const post = new THREE.Mesh(new THREE.CylinderGeometry(0.05, 0.05, 2.35, 10), steelMat);
      post.position.set(sx, 1.18, 0);
      post.castShadow = true;
      g.add(post);
    }
    const roof = new THREE.Mesh(new THREE.BoxGeometry(2.85, 0.12, 0.56), steelMat);
    roof.position.set(0, 2.38, 0);
    roof.castShadow = true;
    const board = new THREE.Mesh(new THREE.BoxGeometry(2.42, 1.32, 0.14), duskGlowMat);
    board.position.set(0, 1.56, 0);
    const frame = new THREE.Mesh(new THREE.BoxGeometry(2.50, 1.40, 0.10), castIronMat);
    frame.position.set(0, 1.56, 0);
    g.add(roof, frame, board);
    group.add(g);
  };
  addShowcase(660, 1042, 0);
  addShowcase(904, 1042, 0);
  addShowcase(460, 425, 0);
  addShowcase(550, 425, 0);

  // =========================================================================
  // 9. 运动区实景绿色铁丝网围栏 + 蓝色篮场立柱 + 标语牌 + 篮筐与球网 (Photos 578, 585, 587, 1230-1247)
  // =========================================================================
  const greenMeshTex = createWireMeshTexture('#1f6e49');
  const fenceMeshMat = new THREE.MeshStandardMaterial({
    map: greenMeshTex,
    transparent: true,
    alphaTest: 0.25,
    side: THREE.DoubleSide,
    roughness: 0.6,
  });
  const bluePostMat = new THREE.MeshStandardMaterial({ color: '#1b6dc4', roughness: 0.45, metalness: 0.35 });
  const greenPostMat = new THREE.MeshStandardMaterial({ color: '#1b6645', roughness: 0.5, metalness: 0.3 });

  const addFenceSegment = (x0Px, z0Px, x1Px, z1Px, heightM, postMat, panelMat) => {
    const [wx0, wz0] = pxToWorld(x0Px, z0Px);
    const [wx1, wz1] = pxToWorld(x1Px, z1Px);
    const len = Math.hypot(wx1 - wx0, wz1 - wz0);
    const angle = Math.atan2(wx1 - wx0, wz1 - wz0);

    const meshTex = panelMat.map.clone();
    meshTex.needsUpdate = true;
    meshTex.repeat.set(Math.max(1, Math.round(len / 1.4)), Math.max(1, Math.round(heightM / 1.4)));
    const localMat = panelMat.clone();
    localMat.map = meshTex;

    const plane = new THREE.Mesh(new THREE.PlaneGeometry(len, heightM), localMat);
    plane.position.set((wx0 + wx1) / 2, heightM / 2 + 0.08, (wz0 + wz1) / 2);
    plane.rotation.y = angle + Math.PI / 2;
    group.add(plane);

    const rail = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.08, len), postMat);
    rail.position.set((wx0 + wx1) / 2, heightM + 0.08, (wz0 + wz1) / 2);
    rail.rotation.y = angle;
    group.add(rail);

    const nPosts = Math.max(2, Math.floor(len / 4.2));
    const postGeo = new THREE.CylinderGeometry(0.055, 0.055, heightM + 0.1, 6);
    const posts = new THREE.InstancedMesh(postGeo, postMat, nPosts + 1);
    for (let i = 0; i <= nPosts; i++) {
      const t = i / nPosts;
      bDummy.position.set(wx0 + (wx1 - wx0) * t, heightM / 2 + 0.08, wz0 + (wz1 - wz0) * t);
      bDummy.rotation.set(0, 0, 0);
      bDummy.scale.set(1, 1, 1);
      bDummy.updateMatrix();
      posts.setMatrixAt(i, bDummy.matrix);
    }
    group.add(posts);
  };

  addFenceSegment(1192, 145, 1192, 410, 2.35, greenPostMat, fenceMeshMat);
  addFenceSegment(1192, 470, 1192, 755, 2.35, greenPostMat, fenceMeshMat);
  addFenceSegment(1192, 145, 1516, 145, 2.35, greenPostMat, fenceMeshMat);
  addFenceSegment(1516, 145, 1516, 755, 2.35, greenPostMat, fenceMeshMat);

  addFenceSegment(1239, 859, 1345, 859, 3.1, bluePostMat, fenceMeshMat);
  addFenceSegment(1385, 859, 1512, 859, 3.1, bluePostMat, fenceMeshMat);
  addFenceSegment(1239, 760, 1239, 859, 3.1, bluePostMat, fenceMeshMat);
  addFenceSegment(1512, 760, 1512, 859, 3.1, bluePostMat, fenceMeshMat);

  const plaqueMat = new THREE.MeshStandardMaterial({ map: createRedPlaqueTexture(), roughness: 0.4, side: THREE.DoubleSide });
  for (const [px, pz, yaw] of [
    [1191.2, 340, -90], [1191.2, 540, -90], [1295, 860, 0], [1445, 860, 0],
  ]) {
    const [wx, wz] = pxToWorld(px, pz);
    const p = new THREE.Mesh(new THREE.PlaneGeometry(1.5, 0.52), plaqueMat);
    p.position.set(wx, 1.55, wz);
    p.rotation.y = THREE.MathUtils.degToRad(yaw);
    group.add(p);
  }

  const sloganChars = ['我', '运', '动', '我', '快', '乐'];
  sloganChars.forEach((ch, idx) => {
    const mat = new THREE.MeshStandardMaterial({ map: createSportBannerTexture(ch), roughness: 0.5, side: THREE.DoubleSide });
    const [wx, wz] = pxToWorld(1262 + idx * 42, 858.2);
    const b = new THREE.Mesh(new THREE.PlaneGeometry(0.95, 1.18), mat);
    b.position.set(wx, 1.95, wz);
    group.add(b);
  });

  const hoopMat = new THREE.MeshStandardMaterial({ color: '#e65525', metalness: 0.5, roughness: 0.35 });
  const netMat = new THREE.MeshStandardMaterial({
    map: createWireMeshTexture('#ffffff'),
    transparent: true,
    alphaTest: 0.2,
    side: THREE.DoubleSide,
  });
  const hoopGeo = new THREE.TorusGeometry(0.24, 0.025, 8, 18);
  const netGeo = new THREE.CylinderGeometry(0.23, 0.14, 0.42, 10, 1, true);

  const hoopSpots = [];
  for (const x of [1306, 1361, 1427, 1480]) {
    for (const sgn of [-1, 1]) hoopSpots.push([x, 810 + 40 * sgn - 2.9 * sgn]);
  }
  for (const x of [1058, 1109, 1160]) {
    for (const z of [193, 291, 388]) {
      for (const sgn of [-1, 1]) hoopSpots.push([x, z + 44 * sgn - 2.9 * sgn]);
    }
  }
  const hoopInst = new THREE.InstancedMesh(hoopGeo, hoopMat, hoopSpots.length);
  const netInst = new THREE.InstancedMesh(netGeo, netMat, hoopSpots.length);
  hoopSpots.forEach(([px, pz], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    bDummy.position.set(wx, 3.15 * s, wz);
    bDummy.rotation.set(Math.PI / 2, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    hoopInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.set(wx, 2.93 * s, wz);
    bDummy.rotation.set(0, 0, 0);
    bDummy.updateMatrix();
    netInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(hoopInst, netInst);

  for (const [zPx, dir] of [[294, -1], [586, 1]]) {
    const [gx, gz] = pxToWorld(1353, zPx);
    const goalW = 24 * worldMeta.mPerPx;
    const goalH = 2.6 * s;
    const goalD = 2.2;
    const backNet = new THREE.Mesh(new THREE.PlaneGeometry(goalW, goalH), netMat);
    backNet.position.set(gx, goalH / 2 + 0.1, gz + dir * goalD);
    const topNet = new THREE.Mesh(new THREE.PlaneGeometry(goalW, goalD), netMat);
    topNet.rotation.x = Math.PI / 2;
    topNet.position.set(gx, goalH + 0.1, gz + dir * goalD / 2);
    group.add(backNet, topNet);
  }

  // =========================================================================
  // 10. 建筑入口墨蓝双开门 + 玻璃雨棚 + 主楼台阶扶手 + 飘动红旗 + 黄昏灯光
  // =========================================================================
  const addEntranceDoorCanopy = (px, pz, yawDeg) => {
    const g = new THREE.Group();
    const [wx, wz] = pxToWorld(px, pz);
    g.position.set(wx, 0.1 * s, wz);
    g.rotation.y = THREE.MathUtils.degToRad(yawDeg);

    const door = new THREE.Mesh(new THREE.BoxGeometry(2.1, 2.75, 0.14), tealDoorMat);
    door.position.set(0, 1.4, 0);
    g.add(door);
    for (const hx of [-0.14, 0.14]) {
      const h = new THREE.Mesh(new THREE.CylinderGeometry(0.025, 0.025, 0.45, 8), brassMat);
      h.position.set(hx, 1.22, 0.10);
      g.add(h);
    }
    const canopy = new THREE.Mesh(new THREE.BoxGeometry(3.2, 0.06, 1.45), glassCanopyMat);
    canopy.position.set(0, 3.15, 0.72);
    g.add(canopy);
    for (const bx of [-1.2, 0, 1.2]) {
      const beam = new THREE.Mesh(new THREE.BoxGeometry(0.07, 0.10, 1.4), steelMat);
      beam.position.set(bx, 3.09, 0.7);
      g.add(beam);
    }
    group.add(g);
  };
  addEntranceDoorCanopy(597.4, 608, 90);
  addEntranceDoorCanopy(976.6, 616, -90);
  addEntranceDoorCanopy(506, 318.8, 0);

  for (const rxPx of [746, 769, 794, 817]) {
    const a = p3(rxPx, 0.95, 683);
    const b = p3(rxPx, 1.98, 665);
    const len = a.distanceTo(b);
    const rail = new THREE.Mesh(new THREE.CylinderGeometry(0.032, 0.032, len, 8), steelMat);
    rail.position.copy(a).add(b).multiplyScalar(0.5);
    rail.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), b.clone().sub(a).normalize());
    group.add(rail);
    for (const t of [0.05, 0.5, 0.95]) {
      const pt = new THREE.Vector3().lerpVectors(a, b, t);
      const post = new THREE.Mesh(new THREE.CylinderGeometry(0.028, 0.028, 0.95, 8), steelMat);
      post.position.set(pt.x, pt.y - 0.48, pt.z);
      group.add(post);
    }
  }

  for (const [x0, z0, x1, z1] of [
    [774, 761, 790, 761], [790, 761, 790, 777],
    [790, 777, 774, 777], [774, 777, 774, 761],
  ]) {
    const a = p3(x0, 1.55, z0);
    const b = p3(x1, 1.55, z1);
    const len = a.distanceTo(b);
    const rail = new THREE.Mesh(new THREE.CylinderGeometry(0.03, 0.03, len, 8), steelMat);
    rail.position.copy(a).add(b).multiplyScalar(0.5);
    rail.quaternion.setFromUnitVectors(new THREE.Vector3(0, 1, 0), b.clone().sub(a).normalize());
    group.add(rail);
    const cornerPost = new THREE.Mesh(new THREE.CylinderGeometry(0.04, 0.04, 0.9, 8), steelMat);
    cornerPost.position.set(a.x, a.y - 0.45, a.z);
    group.add(cornerPost);
  }

  const flagGeo = new THREE.PlaneGeometry(3.6, 2.4, 14, 6);
  flagGeo.translate(1.8, 0, 0);
  const flagBasePos = new Float32Array(flagGeo.attributes.position.array);
  const flagMat = new THREE.MeshStandardMaterial({
    color: '#c4231e',
    roughness: 0.72,
    side: THREE.DoubleSide,
  });
  const wavingFlag = new THREE.Mesh(flagGeo, flagMat);
  wavingFlag.position.copy(p3(782, 13.85, 769));
  wavingFlag.castShadow = true;
  group.add(wavingFlag);

  const lampGlobeGeo = new THREE.SphereGeometry(0.36, 10, 8);
  const lampCoords = [];
  for (const x of [598, 636, 927, 964]) {
    for (let z = 714; z < 1070; z += 62) lampCoords.push([x, 6.28, z]);
  }
  for (let x = 105; x < 1451; x += 92) {
    for (const z of [1085, 1127]) lampCoords.push([x, 7.38, z + (z > 1106 ? -6 : 6)]);
  }
  const lampInst = new THREE.InstancedMesh(lampGlobeGeo, duskGlowMat, lampCoords.length);
  lampCoords.forEach(([px, h, pz], i) => {
    const pt = p3(px, h, pz);
    bDummy.position.copy(pt);
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    lampInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(lampInst);

  // =========================================================================
  // 11. 蓝面红架室外乒乓球台 (Photos 1210 & 1248)、校园名人胸像雕塑 (Photo 1269)、校门道闸
  // =========================================================================
  const ppTopMat = new THREE.MeshStandardMaterial({ color: '#1b64ab', roughness: 0.42 });
  const ppLegMat = new THREE.MeshStandardMaterial({ color: '#b82a2a', roughness: 0.5, metalness: 0.35 });
  const ppWhiteMat = new THREE.MeshStandardMaterial({ color: '#f2f5f7', roughness: 0.7 });
  const ppCoords = [];
  for (let x = 1015; x <= 1165; x += 28) ppCoords.push([x, 822]);
  for (let x = 415; x <= 565; x += 28) ppCoords.push([x, 822]);
  const ppTopInst = new THREE.InstancedMesh(new THREE.BoxGeometry(2.74, 0.06, 1.52), ppTopMat, ppCoords.length);
  const ppNetInst = new THREE.InstancedMesh(new THREE.BoxGeometry(0.03, 0.16, 1.58), ppWhiteMat, ppCoords.length);
  const ppLegInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.9, 0.70, 0.92), ppLegMat, ppCoords.length);
  ppCoords.forEach(([px, pz], i) => {
    const [wx, wz] = pxToWorld(px, pz);
    const y0 = 0.08 * s;
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.position.set(wx, y0 + 0.76, wz); bDummy.updateMatrix(); ppTopInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.set(wx, y0 + 0.87, wz); bDummy.updateMatrix(); ppNetInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.set(wx, y0 + 0.36, wz); bDummy.updateMatrix(); ppLegInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(ppTopInst, ppNetInst, ppLegInst);

  // Campus cultural bust statue on dark marble plinth (Photo 1269)
  const bustGroup = new THREE.Group();
  const [bx, bz] = pxToWorld(735, 1068);
  bustGroup.position.set(bx, 0.11 * s, bz);
  const marbleMat = new THREE.MeshStandardMaterial({ color: '#272c33', roughness: 0.25, metalness: 0.18 });
  const bronzeMat = new THREE.MeshStandardMaterial({ color: '#46382c', roughness: 0.35, metalness: 0.72 });
  const plinth = new THREE.Mesh(new THREE.BoxGeometry(0.95, 1.45, 0.95), marbleMat);
  plinth.position.y = 0.725;
  const bustTorso = new THREE.Mesh(new THREE.CylinderGeometry(0.24, 0.32, 0.42, 12), bronzeMat);
  bustTorso.position.y = 1.66;
  const bustHead = new THREE.Mesh(new THREE.SphereGeometry(0.18, 14, 12), bronzeMat);
  bustHead.position.y = 2.02;
  bustGroup.add(plinth, bustTorso, bustHead);
  group.add(bustGroup);

  // Southeast Gate vehicle barrier gates (道闸) on both entry lanes (z=1071 & z=1141)
  const barrierArmMat = new THREE.MeshStandardMaterial({ color: '#e6392e', roughness: 0.45 });
  for (const gzPx of [1072, 1140]) {
    const [gx, gz] = pxToWorld(1476, gzPx);
    const box = new THREE.Mesh(new THREE.BoxGeometry(0.36, 1.05, 0.36), steelMat);
    box.position.set(gx, 0.62, gz);
    const arm = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.08, 3.8), barrierArmMat);
    arm.position.set(gx, 1.02, gz + (gzPx < 1106 ? 1.9 : -1.9));
    group.add(box, arm);
  }

  // =========================================================================
  // 12. cf40620 实景照片细节（屋顶钢架/走廊出口牌与喇叭/直饮水亭/石桌凳/成对空调外机/101室吊扇灯条后墙标语桶装水）
  // =========================================================================
  // 12a. Rooftop steel truss backing behind East/West golden 创中国名校 signs (Photo 80)
  const trussPostGeo = new THREE.BoxGeometry(0.14, 3.4, 0.14);
  const trussCoords = [];
  for (const [rx, rz] of [[1112, 797.8], [457, 786.8]]) {
    for (let dx = -10.5; dx <= 10.5; dx += 3.5) {
      trussCoords.push([rx + dx / worldMeta.mPerPx, 17.0, rz]);
    }
  }
  const trussInst = new THREE.InstancedMesh(trussPostGeo, steelMat, trussCoords.length);
  trussCoords.forEach(([px, h, pz], i) => {
    bDummy.position.copy(p3(px, h, pz));
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    trussInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(trussInst);

  // 12b. Corridor green exit signs (安全出口) & corner horn speakers (Photo 80)
  const exitMat = new THREE.MeshStandardMaterial({
    color: '#199e4b',
    emissive: '#14b855',
    emissiveIntensity: 0.95,
    roughness: 0.3,
  });
  const exitGeo = new THREE.BoxGeometry(0.46, 0.20, 0.06);
  const speakerGeo = new THREE.ConeGeometry(0.16, 0.26, 8);
  const corridorNodes = [
    [605, 3.15, 712], [605, 3.15, 788], [958, 3.15, 712], [958, 3.15, 788],
    [762, 3.45, 656], [801, 3.45, 656], [503, 2.72, 785.8], [1055, 2.72, 785.8],
  ];
  const exitInst = new THREE.InstancedMesh(exitGeo, exitMat, corridorNodes.length);
  const speakerInst = new THREE.InstancedMesh(speakerGeo, ppWhiteMat, corridorNodes.length);
  corridorNodes.forEach(([px, h, pz], i) => {
    bDummy.position.copy(p3(px, h, pz));
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    exitInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.copy(p3(px + 2.2, h + 0.15, pz));
    bDummy.rotation.set(Math.PI * 0.38, 0, 0);
    bDummy.updateMatrix();
    speakerInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(exitInst, speakerInst);

  // 12c. Blue-white drinking-water kiosks & stone picnic table/bench sets (Photos 53, 54, 84)
  const kioskBlueMat = new THREE.MeshStandardMaterial({ color: '#1b6dc4', roughness: 0.42, metalness: 0.22 });
  const stoneMat = new THREE.MeshStandardMaterial({ color: '#c4c2bc', roughness: 0.85 });
  const kioskSpots = [[644, 725], [918, 725], [712, 818], [852, 818], [1165, 742]];
  const kioskBodyInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.15, 1.55, 0.72), ppWhiteMat, kioskSpots.length);
  const kioskRoofInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.32, 0.16, 0.88), kioskBlueMat, kioskSpots.length);
  kioskSpots.forEach(([px, pz], i) => {
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.position.copy(p3(px, 0.86, pz)); bDummy.updateMatrix(); kioskBodyInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.copy(p3(px, 1.70, pz)); bDummy.updateMatrix(); kioskRoofInst.setMatrixAt(i, bDummy.matrix);
  });
  const picnicSpots = [[662, 744], [662, 774], [902, 744], [902, 774], [696, 842], [866, 842]];
  const picnicTopInst = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.62, 0.62, 0.08, 14), stoneMat, picnicSpots.length);
  const picnicBaseInst = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.18, 0.24, 0.72, 10), stoneMat, picnicSpots.length);
  const stoolInst = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.20, 0.20, 0.42, 10), stoneMat, picnicSpots.length * 4);
  picnicSpots.forEach(([px, pz], i) => {
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.position.copy(p3(px, 0.78, pz)); bDummy.updateMatrix(); picnicTopInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.copy(p3(px, 0.40, pz)); bDummy.updateMatrix(); picnicBaseInst.setMatrixAt(i, bDummy.matrix);
    for (let k = 0; k < 4; k++) {
      const ang = k * Math.PI * 0.5;
      bDummy.position.copy(p3(px + Math.cos(ang) * 3.1, 0.26, pz + Math.sin(ang) * 3.1));
      bDummy.updateMatrix();
      stoolInst.setMatrixAt(i * 4 + k, bDummy.matrix);
    }
  });
  group.add(kioskBodyInst, kioskRoofInst, picnicTopInst, picnicBaseInst, stoolInst);

  // 12d. Paired stacked outdoor AC units & Classroom 101 interior props (Photos 53, 54, 60, 71)
  const cfAcBoxGeo = new THREE.BoxGeometry(0.84, 0.56, 0.34);
  const cfAcCoords = [];
  for (const ax of [520, 560, 600, 960, 1000, 1040]) {
    for (const ay of [2.4, 5.8, 9.2]) cfAcCoords.push([ax, ay, 756.5]);
  }
  const cfAcInst = new THREE.InstancedMesh(cfAcBoxGeo, ppWhiteMat, cfAcCoords.length);
  cfAcCoords.forEach(([px, h, pz], i) => {
    bDummy.position.copy(p3(px, h, pz));
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    cfAcInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(cfAcInst);

  // Classroom 101 ceiling fans, LED panels, rear coastal banner & stacked 18.9L water jugs (Photo 71)
  const crFanHubGeo = new THREE.CylinderGeometry(0.14, 0.14, 0.18, 10);
  const crFanBladeGeo = new THREE.BoxGeometry(1.15, 0.02, 0.14);
  const crFans = [[491, 770], [491, 779], [502, 770], [502, 779]];
  const crFanGroup = new THREE.Group();
  crFans.forEach(([px, pz]) => {
    const fg = new THREE.Group();
    fg.position.copy(p3(px, 2.95, pz));
    fg.add(new THREE.Mesh(crFanHubGeo, ppWhiteMat));
    for (let b = 0; b < 3; b++) {
      const blade = new THREE.Mesh(crFanBladeGeo, ppWhiteMat);
      blade.rotation.y = (b * Math.PI * 2) / 3;
      blade.position.set(Math.cos(blade.rotation.y) * 0.35, -0.02, -Math.sin(blade.rotation.y) * 0.35);
      fg.add(blade);
    }
    crFanGroup.add(fg);
  });
  group.add(crFanGroup);

  const jugMat = new THREE.MeshStandardMaterial({ color: '#2b82d4', roughness: 0.25, metalness: 0.08 });
  const jugGeo = new THREE.CylinderGeometry(0.135, 0.135, 0.44, 10);
  const jugInst = new THREE.InstancedMesh(jugGeo, jugMat, 4);
  [[510.0, 0.30, 763.5], [510.9, 0.30, 763.5], [510.4, 0.74, 763.5], [510.2, 0.30, 764.5]].forEach(([px, h, pz], i) => {
    bDummy.position.copy(p3(px, h, pz));
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    jugInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(jugInst);

  addSignPlane(
    createBannerTexture('落实“背会、听懂、会做”   追求“学精、用熟、善成”', '#166cbc', '#fcf6e0'),
    511.2, 2.62, 774.5, 4.8, 0.56, -90
  );
  addSignPlane(
    createBannerTexture('每日学习任务', '#1c362a', '#f4f6ee'),
    511.2, 1.58, 774.5, 4.0, 1.32, -90
  );

  // 12e. Classroom 101 LED ceiling tubes, dark blue-grey steel transom door & white wainscoting (Photo 71)
  const crLedMat = new THREE.MeshStandardMaterial({ color: '#f8fafc', emissive: '#e0f2fe', emissiveIntensity: 0.65, roughness: 0.25 });
  const crLedInst = new THREE.InstancedMesh(new THREE.BoxGeometry(1.1, 0.05, 0.26), crLedMat, 6);
  [[487.5, 767.5], [487.5, 780.5], [496.5, 767.5], [496.5, 780.5], [505.5, 767.5], [505.5, 780.5]].forEach(([px, pz], i) => {
    bDummy.position.copy(p3(px, 3.22, pz));
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    crLedInst.setMatrixAt(i, bDummy.matrix);
  });
  const crDoorSteelMat = new THREE.MeshStandardMaterial({ color: '#3b4a59', roughness: 0.45, metalness: 0.6 });
  const crTransomDoor = new THREE.Mesh(new THREE.BoxGeometry(1.25, 2.38, 0.09), crDoorSteelMat);
  crTransomDoor.position.copy(p3(503.0, 1.24, 786.0));
  group.add(crLedInst, crTransomDoor);

  // 12f. 1F window security bars, white PVC downspouts & road expansion joints (Photos 49, 53, 54, 60)
  const pipeGeo = new THREE.CylinderGeometry(0.055, 0.055, 13.8, 8);
  const pipeCoords = [[450, 757], [530, 757], [608, 757], [952, 757], [1035, 757], [1115, 757]];
  const pipeInst = new THREE.InstancedMesh(pipeGeo, ppWhiteMat, pipeCoords.length);
  pipeCoords.forEach(([px, pz], i) => {
    bDummy.position.copy(p3(px, 6.95, pz));
    bDummy.rotation.set(0, 0, 0);
    bDummy.scale.set(1, 1, 1);
    bDummy.updateMatrix();
    pipeInst.setMatrixAt(i, bDummy.matrix);
  });
  const secBarInst = new THREE.InstancedMesh(new THREE.BoxGeometry(2.1, 1.45, 0.06), steelMat, pipeCoords.length);
  pipeCoords.forEach(([px, pz], i) => {
    bDummy.position.copy(p3(px + 8, 1.85, pz + 0.4));
    bDummy.updateMatrix();
    secBarInst.setMatrixAt(i, bDummy.matrix);
  });
  const jointMat = new THREE.MeshStandardMaterial({ color: '#2b2d30', roughness: 0.92 });
  const jointXs = [];
  for (let x = 220; x <= 1440; x += 26) jointXs.push(x);
  const jointInst = new THREE.InstancedMesh(new THREE.BoxGeometry(0.08, 0.02, 11.5), jointMat, jointXs.length);
  jointXs.forEach((px, i) => {
    bDummy.position.copy(p3(px, 0.145, 1106.0));
    bDummy.updateMatrix();
    jointInst.setMatrixAt(i, bDummy.matrix);
  });
  group.add(pipeInst, secBarInst, jointInst);

  // 12g. White-painted tree rings (Photo 50), Golden Ginkgo Canopy (Photo 75) & Off-campus Beige Apartments (Photos 49, 64)
  const ringMat = new THREE.MeshStandardMaterial({ color: '#dc2626', roughness: 0.72 });
  const whiteTrunkInst = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.24, 0.27, 1.15, 8), ppWhiteMat, 14);
  const redBandInst = new THREE.InstancedMesh(new THREE.CylinderGeometry(0.255, 0.255, 0.14, 8), ringMat, 14);
  for (let i = 0; i < 14; i++) {
    const px = 640 + i * 56;
    const pz = i % 2 === 0 ? 1074 : 1138;
    bDummy.position.copy(p3(px, 0.62, pz)); bDummy.updateMatrix(); whiteTrunkInst.setMatrixAt(i, bDummy.matrix);
    bDummy.position.copy(p3(px, 1.18, pz)); bDummy.updateMatrix(); redBandInst.setMatrixAt(i, bDummy.matrix);
  }
  const ginkgoMat = new THREE.MeshStandardMaterial({ color: '#e5b822', roughness: 0.76 });
  const ginkgoSpots = [[684, 192], [706, 206], [728, 194], [694, 224], [720, 228], [676, 214]];
  const ginkgoInst = new THREE.InstancedMesh(new THREE.SphereGeometry(2.6, 10, 8), ginkgoMat, ginkgoSpots.length);
  ginkgoSpots.forEach(([px, pz], i) => {
    bDummy.position.copy(p3(px, 5.4, pz));
    bDummy.scale.set(1.15, 0.85, 1.15);
    bDummy.updateMatrix();
    ginkgoInst.setMatrixAt(i, bDummy.matrix);
  });
  bDummy.scale.set(1, 1, 1);

  const aptMat = new THREE.MeshStandardMaterial({ color: '#d8c9b0', roughness: 0.86 });
  const balcMat = new THREE.MeshStandardMaterial({ color: '#5c5346', roughness: 0.75 });
  const aptSpots = [[420, -48], [680, -48], [940, -48], [1220, -48], [1615, 290], [1615, 520]];
  const aptInst = new THREE.InstancedMesh(new THREE.BoxGeometry(28, 22, 13), aptMat, aptSpots.length);
  const aptBalcInst = new THREE.InstancedMesh(new THREE.BoxGeometry(28.3, 1.1, 13.3), balcMat, aptSpots.length * 3);
  aptSpots.forEach(([px, pz], i) => {
    bDummy.position.copy(p3(px, 11.0, pz)); bDummy.updateMatrix(); aptInst.setMatrixAt(i, bDummy.matrix);
    for (let fl = 0; fl < 3; fl++) {
      bDummy.position.copy(p3(px, 5.0 + fl * 5.2, pz));
      bDummy.updateMatrix();
      aptBalcInst.setMatrixAt(i * 3 + fl, bDummy.matrix);
    }
  });
  group.add(whiteTrunkInst, redBandInst, ginkgoInst, aptInst, aptBalcInst);

  let lastFlagAnim = 0;
  function updateAnimation(timeSec) {
    // Throttle flag wave to ~24Hz & skip expensive computeVertexNormals — silky smooth with ~0ms CPU
    if (timeSec - lastFlagAnim < 0.042) return;
    lastFlagAnim = timeSec;
    const pos = flagGeo.attributes.position;
    for (let i = 0; i < pos.count; i++) {
      const bx = flagBasePos[i * 3];
      const by = flagBasePos[i * 3 + 1];
      const amp = (bx / 3.6) * 0.28;
      pos.setZ(i, Math.sin(bx * 2.4 - timeSec * 4.2 + by * 0.5) * amp);
    }
    pos.needsUpdate = true;
  }

  function setTimePreset(preset) {
    duskGlowMat.emissiveIntensity = preset === 'dusk' ? 1.85 : 0.06;
    lanternMat.emissiveIntensity = preset === 'dusk' ? 1.15 : 0.18;
  }

  return {
    group,
    updateAnimation,
    setTimePreset,
  };
}
