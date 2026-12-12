// R2 coordinate conversion, zone lookup, and curated first-person spawn points.
// Matches lab/campus.py & lab/R2/registration.json exactly:
//   worldX = (px - 781.5) * metres_per_rectified_pixel
//   worldZ = (pz - 655.0) * metres_per_rectified_pixel
//   worldY = rawH * layout.uniformScale

export function createWorldMeta(layout, registration) {
  const originPx = registration.pixel_origin || [781.5, 655.0];
  const mPerPx = registration.metres_per_rectified_pixel;
  const uniformScale = layout.uniformScale || (mPerPx / 0.30);

  function pxToWorld(px, pz) {
    return [
      (px - originPx[0]) * mPerPx,
      (pz - originPx[1]) * mPerPx,
    ];
  }

  function worldToPx(wx, wz) {
    return [
      wx / mPerPx + originPx[0],
      wz / mPerPx + originPx[1],
    ];
  }

  function rawHeightToWorld(h) {
    return h * uniformScale;
  }

  function computeYaw(fromPx, fromPz, toPx, toPz) {
    const [x0, z0] = pxToWorld(fromPx, fromPz);
    const [x1, z1] = pxToWorld(toPx, toPz);
    return Math.atan2(-(x1 - x0), -(z1 - z0));
  }

  // 12 curated spawn points across the R2 campus (verified clear of building footprints)
  const rawSpawns = [
    {
      id: 'plaza',
      name: '主楼广场',
      group: 'P',
      posPx: [764, 842],
      lookPx: [782, 635],
      pitch: 0.06,
      hint: '正对主楼中段玻璃门厅、顶部金球与升旗台，向前可直达主楼六级台阶。',
    },
    {
      id: 'gate',
      name: '东南校门',
      group: 'K',
      posPx: [1555, 1106],
      lookPx: [1468, 1106],
      pitch: 0.02,
      hint: '门前视角正对“蓝光中学”校名墙与双侧白色张拉篷，可从两侧通道步入校园。',
    },
    {
      id: 'avenue',
      name: '林荫大道',
      group: 'V',
      posPx: [1040, 1104],
      lookPx: [790, 1104],
      pitch: 0.0,
      hint: '校园南侧东西向林荫主干道，直通主楼广场南端雕塑。',
    },
    {
      id: 'east_wing',
      name: '东翼教学区与连廊',
      group: 'E',
      posPx: [950, 692],
      lookPx: [1030, 645],
      pitch: 0.03,
      hint: '位于东侧转角架空连廊旁，可直接从连廊下方穿行进入东翼庭院。',
    },
    {
      id: 'west_wing',
      name: '西翼教学区与连廊',
      group: 'W',
      posPx: [617, 692],
      lookPx: [540, 640],
      pitch: 0.03,
      hint: '位于西侧转角架空连廊旁，可直接从连廊下方穿行进入西翼庭院。',
    },
    {
      id: 'dining',
      name: '师生食府',
      group: 'F',
      posPx: [506, 418],
      lookPx: [506, 305],
      pitch: 0.06,
      hint: '食府前场开阔区，正对三层开敞外廊、入口台阶及“师生食府”招牌。',
    },
    {
      id: 'red_hall',
      name: '红色长廊楼',
      group: 'R',
      posPx: [488, 545],
      lookPx: [488, 480],
      pitch: 0.04,
      hint: '近观三层酒红长廊立面与屋顶独立标识带。',
    },
    {
      id: 'arch_hall',
      name: '双跨弧顶建筑',
      group: 'H',
      posPx: [948, 558],
      lookPx: [1068, 535],
      pitch: 0.03,
      hint: '校园东侧浅蓝双跨弧顶建筑外侧主道视角。',
    },
    {
      id: 'track',
      name: '田径场与足球场',
      group: 'T',
      posPx: [1222, 440],
      lookPx: [1353, 440],
      pitch: 0.01,
      hint: '站在红色跑道西侧，纵览足球场绿茵草坪与高杆照明塔。',
    },
    {
      id: 'courts',
      name: '南侧球场区',
      group: 'C2',
      posPx: [1365, 882],
      lookPx: [1365, 790],
      pitch: 0.01,
      hint: '南侧四块室外球场前沿道路，北望田径场。',
    },
    {
      id: 'garden',
      name: '后园中轴',
      group: 'J',
      posPx: [789, 200],
      lookPx: [789, 534],
      pitch: 0.01,
      hint: '主楼北侧后园中轴步道，两侧为对称绿篱与园林树丛。',
    },
    {
      id: 'west_blocks',
      name: '西侧楼群主道',
      group: 'B6',
      posPx: [358, 645],
      lookPx: [230, 480],
      pitch: 0.04,
      hint: '西侧八排六层建筑群（粉红坡顶与灰顶相间）沿街主通道。',
    },
  ];

  const spawns = rawSpawns.map((s) => {
    const [wx, wz] = pxToWorld(s.posPx[0], s.posPx[1]);
    return {
      ...s,
      x: wx,
      z: wz,
      yaw: computeYaw(s.posPx[0], s.posPx[1], s.lookPx[0], s.lookPx[1]),
    };
  });

  // Campus outer boundary polygon in world coordinates (12 vertices from OSM registration)
  const campusPolygon = (registration.map_to_image || []).slice(0, 12).map(([px, pz]) => pxToWorld(px, pz));

  // Gate observation apron outside Southeast Gate so users can walk out and view the school name wall
  const gateApronBounds = (() => {
    const [xMin, zMin] = pxToWorld(1435, 1020);
    const [xMax, zMax] = pxToWorld(1620, 1200);
    return { xMin, xMax, zMin, zMax };
  })();

  // Ordered priority list for live zone detection at ground level
  const zoneOrder = [
    'K', 'F', 'R', 'H', 'A', 'W', 'E', 'P', 'T', 'C1', 'C2',
    'B1', 'B2', 'B3', 'B4', 'B5', 'B6', 'B7', 'B8', 'J', 'G',
  ];

  function detectZone(wx, wz) {
    for (const key of zoneOrder) {
      const g = layout.groups[key];
      if (!g || !g.bounds) continue;
      // Rear garden (J) bounds span stray tables across campus; restrict zone label to actual north garden
      if (key === 'J') {
        if (wx >= -56 && wx <= 56 && wz >= -170 && wz <= -44) {
          return { key, name: g.name, note: g.note };
        }
        continue;
      }
      const [[x0, , z0], [x1, , z1]] = g.bounds;
      const pad = key === 'K' ? 28 : key === 'F' ? 26 : (key === 'R' || key === 'H') ? 10 : (key === 'G' || key === 'P') ? 2 : 10;
      if (wx >= x0 - pad && wx <= x1 + pad && wz >= z0 - pad && wz <= z1 + pad) {
        return { key, name: g.name, note: g.note };
      }
    }
    return {
      key: 'campus',
      name: '蓝光中学校园',
      note: 'R2 全校航拍校正模型 · 自由漫游中',
    };
  }

  return {
    originPx,
    mPerPx,
    uniformScale,
    pxToWorld,
    worldToPx,
    rawHeightToWorld,
    spawns,
    campusPolygon,
    gateApronBounds,
    detectZone,
    layout,
    registration,
  };
}
