"""Build public Pages output (v2.1.0: Overview + High-Precision 1P/3P Campus Roaming).
Run python3 -I tools/build.py from the repository.
Inputs: npm ci --ignore-scripts; Release v2.0.0 & v2.1.0 files in payload/ (or ../release/ + ../release_v2_1/).
The site's only imagery is the building model, verified PBR/tree assets, and release aerial footage.
"""
import base64, gzip, hashlib, json, os, re, shutil, subprocess, sys, zipfile
from pathlib import Path
from html import escape

root = Path(__file__).resolve().parents[1]
lab = root / 'lab'
data = lab / 'R2'
src = root / 'src'
walk_src = root / 'walk-src'
out = root / 'dist'

read = lambda p: p.read_text(encoding='utf8')
get = lambda p: json.loads(read(p))
js = lambda v: json.dumps(v, ensure_ascii=False, separators=(',', ':')).replace('</', '<\\/')

required = ['languang-r2.glb', 'web-media.zip'] + [f'v{i}-comparison.mp4' for i in (1, 2, 3)]
checks = get(root / 'release-inputs.json')

# Resolve each input independently. A pre-existing payload/ directory may only
# contain the newer roaming archive, while legacy releases remain in ../release.
# Selecting by directory alone made that valid mixed layout fail unnecessarily.
payload_dir = root / 'payload'
legacy_base_dir = root.parent / 'release'
legacy_walk_dir = root.parent / 'release_v2_1'

def resolve_asset(name, candidates):
    for directory in candidates:
        candidate = directory / name
        if candidate.is_file():
            return candidate
    return None

asset_paths = {
    name: resolve_asset(name, [payload_dir, legacy_base_dir])
    for name in required
}
walk_zip_path = resolve_asset('walk-assets-v2.1.0.zip', [payload_dir, legacy_walk_dir])
missing = [name for name, path in asset_paths.items() if path is None]
if walk_zip_path is None:
    missing.append('walk-assets-v2.1.0.zip')
if missing:
    searched = ', '.join(str(path) for path in [payload_dir, legacy_base_dir, legacy_walk_dir])
    raise FileNotFoundError(
        'Missing build inputs: ' + ', '.join(missing) +
        f'. Run `npm run assets:fetch` to download verified files into {payload_dir}. '
        f'Searched: {searched}'
    )
for name in required:
    if hashlib.sha256(asset_paths[name].read_bytes()).hexdigest() != checks[name]:
        raise ValueError('Release checksum mismatch: ' + name)

if hashlib.sha256(walk_zip_path.read_bytes()).hexdigest() != checks['walk-assets-v2.1.0.zip']:
    raise ValueError('Release checksum mismatch: walk-assets-v2.1.0.zip')

if out.exists() and not (out / '.campus-build').is_file() and any(out.iterdir()):
    raise FileExistsError('dist contains other files; build in a clean copy')
out.mkdir(exist_ok=True)
(out / '.campus-build').write_text('v2.1.0')

for name in ['cam0.jpg', 'cam1.jpg', 'cam2.jpg', 'cam3.jpg', 'Three-LICENSE.txt']:
    shutil.copyfile(root / 'site' / name, out / name)
for name in required[2:]:
    shutil.copyfile(asset_paths[name], out / name)

with zipfile.ZipFile(asset_paths['web-media.zip']) as z:
    approved = {f'{a}-v{i}.{ext}' for i in (1, 2, 3) for a, ext in [('frame', 'jpg'), ('reference', 'mp4')]}
    if set(z.namelist()) != approved or len(z.infolist()) != 6:
        raise ValueError('Unexpected media archive contents')
    for name in sorted(approved):
        (out / name).write_bytes(z.read(name))

model = asset_paths['languang-r2.glb'].read_bytes()
(out / 'campus.glb.gz').write_bytes(gzip.compress(model, compresslevel=7, mtime=0))

layout = get(data / 'layout.json')
cameras = get(data / 'cameras.json')
tracks = get(data / '航拍相机.json')
reg = get(data / 'registration.json')

# Local vector site plan (no satellite tiles)
pts = lambda arr: ' '.join('%.1f,%.1f' % tuple(x) for x in arr)
svg = [
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1640 1430" width="1640" height="1430" font-family="Microsoft YaHei,Noto Sans CJK SC,sans-serif" font-size="22" fill="#153d50">',
    '<rect width="1640" height="1430" fill="#edf4f6"/>',
    '<text x="60" y="48" font-size="29" font-weight="700">蓝光中学　建筑与场地示意</text>',
    '<g transform="translate(10 30)">',
    f'<polygon points="{pts(reg["map_to_image"][:12])}" stroke="#2b706b" stroke-width="5" fill="#deebe0"/>'
]
def rect(x, y, w, h, color, stroke='none', rx=3):
    svg.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{color}" stroke="{stroke}" stroke-width="3"/>')
def label(x, y, text, size=23, fill='#173b4c'):
    svg.append(f'<text x="{x}" y="{y}" fill="{fill}" text-anchor="middle" font-size="{size}" font-weight="600">{escape(text)}</text>')
for x, y, w, h in [(344, 100, 22, 1000), (602, 105, 30, 1000), (930, 100, 32, 1000), (370, 434, 830, 18), (60, 1087, 1480, 38), (654, 658, 261, 396), (640, 365, 280, 49), (1200, 750, 22, 339)]:
    rect(x, y, w, h, '#fafbf9')
rect(1194, 141, 321, 617, '#c77361', 'none', 160)
rect(1222, 170, 265, 558, '#91b78e', 'white', 129)
rect(1240, 264, 226, 351, '#78a87b', 'white')
rect(1240, 439, 226, 3, 'white')
for start, xs, ys, w, h in [(140, 3, 3, 55, 97), (760, 4, 1, 63, 94)]:
    for i in range(xs):
        for j in range(ys):
            rect((1011 if xs == 3 else 1240) + i * (w + 5), start + j * (h + 6), w, h, '#d98962', 'white')
for key, v in layout['blocks'].items():
    l, r, t, b = v['rect']
    g = v['group']
    rect(l, t, r - l, b - t, '#cf6649' if g == 'L' else '#18465c' if g == 'A' else '#38687a')
    if key[0] == 'B':
        label((l + r) / 2, (t + b) / 2 + 8, '西侧 ' + key, 21, 'white')
for x, y, t in [(504, 265, '食府'), (490, 481, '红色长廊楼'), (782, 642, '主楼'), (480, 706, '西翼'), (1088, 710, '东翼'), (782, 858, '广场'), (1355, 385, '田径场'), (782, 251, '后园'), (1360, 998, '东南校门'), (1075, 469, '双跨弧顶楼'), (1140, 122, '北侧球场'), (1378, 892, '南侧球场')]:
    label(x, y, t, 23, 'white' if t in ['食府', '主楼', '红色长廊楼', '田径场'] else '#143749')
svg.extend(['</g>', '<text x="55" y="1390" font-size="21">深蓝为建筑，橙红为连廊。楼位和边界仅供参考，不作测绘使用。</text>', '<text x="1585" y="1390" font-size="20" text-anchor="end">© OpenStreetMap contributors · ODbL 1.0</text></svg>'])
plan = ''.join(svg)
(out / 'plan.svg').write_text(plan, encoding='utf8')

repo = os.getenv('GITHUB_REPOSITORY', '')
if repo and not re.fullmatch(r'[A-Za-z0-9-]+/[A-Za-z0-9_.-]+', repo):
    raise ValueError('Invalid repository name')
release = f'<a target="_blank" rel="noreferrer" href="https://github.com/{repo}/releases/tag/v2.1.0">模型与独显离线版 (v2.1.0)</a>' if repo else ''

subprocess.run([sys.executable, '-I', '-X', 'utf8', 'integrate.py'], cwd=lab, check=True)
html = (
    read(lab / 'live.html')
    .replace('</style>', read(src / 'campus.css') + '</style>')
    .replace('</nav>', '<a class="walk-link" href="./walk/">第一/第三人称漫游</a><button type="button" id="watch">看成片</button></nav>')
    .replace('<footer>', read(src / 'cinema.html') + '<footer>')
    .replace('</footer>', release + '</footer>')
    .replace('卫星叠图', '校园图')
    .replace('地图校界与模型轮廓', '校园平面示意图')
    .replace('正在读取本地三维模型…', '正在加载三维校园…')
    .replace('楼高、树位与局部道路为估计。原图与模型存在偏差，供实景核对。', 'R2 外部体量校正模型（v2.1.0 新增高精第一/第三人称实景漫游）。')
    .replace('<title>', '<meta name="campus-version" content="v2.1.0"><link rel="icon" href="data:,"><title>')
)
code = (
    read(lab / 'live.js')
    .replace('卫星图与全校轮廓', '校园平面示意图')
    .replace('青线为模型投影，粉线为连廊，黄线为 OpenStreetMap 校界与足球场。', '深蓝为楼栋，橙红为连廊，外沿参照 OpenStreetMap 校界。')
    .replace('请用 Edge 或 Chrome 打开本地文件。', '请检查视频是否加载成功，或选择“看成片”。')
    .replace('或直接查看同目录下的 MP4 对照。', '或直接选择“看成片”。')
)
common = 'const flightData=' + js(tracks) + ',cameras=' + js(cameras) + ',layout=' + js(layout) + ';'

esbuild_bin = root / 'node_modules/.bin' / ('esbuild.cmd' if os.name == 'nt' else 'esbuild')
def bundle(source):
    return subprocess.check_output(
        [str(esbuild_bin), '--bundle', '--minify', '--target=es2020', '--sourcefile=campus.js'],
        cwd=root,
        input=source.encode('utf8')
    ).decode('utf8')

loader = '''const res=await fetch('./campus.glb.gz');if(!res.ok)throw Error('Model load '+res.status);let bytes=new Uint8Array(await res.arrayBuffer());
if(bytes[0]===31&&bytes[1]===139){const stream=new Blob([bytes]).stream().pipeThrough(new DecompressionStream('gzip'));bytes=new Uint8Array(await new Response(stream).arrayBuffer())}let bin=bytes;'''
if 'let bin=Uint8Array.from(atob(model)' not in code:
    raise ValueError('Missing model loader anchor')
code = (
    code.replace('let bin=Uint8Array.from(atob(model),c=>c.charCodeAt(0));', loader)
    .replace('if(objectURL)URL.revokeObjectURL(objectURL);', '')
    .replace('objectURL=clipFrom(sh.source);', "objectURL=new URL('./reference-v'+sh.source+'.mp4',document.baseURI).href;")
)
code = code[:code.index('function clipFrom(n)')] + code[code.index('function selectFlight(sh)'):]
code = code.replace('当前窗口未启用 WebGL 2，显示模型静态渲染。请用 Chrome 或 Edge 打开以旋转。', '三维视图未能加载，已显示静态图。可点“看成片”浏览视频。')
vars_js = common + "const refs=[1,2,3].map(i=>'./frame-v'+i+'.jpg'),stills=[0,1,2,3].map(i=>'./cam'+i+'.jpg');"
(out / 'viewer.js').write_text(bundle(vars_js + '\n' + code + '\n' + read(src / 'cinema.js')), encoding='utf8')
html = html.replace('@@MAP@@', 'plan.svg').replace('<script>@@VARS@@</script><script>@@BUNDLE@@</script>', '<script src="./viewer.js" defer></script>')
(out / 'index.html').write_text(html, encoding='utf8')

# Build v2.1.0 High-Precision First/Third-Person Roaming sub-app in dist/walk/
walk_out = out / 'walk'
walk_tex_out = walk_out / 'tex'
walk_out.mkdir(exist_ok=True)
walk_tex_out.mkdir(exist_ok=True)

web_textures = {}
with zipfile.ZipFile(walk_zip_path) as z:
    for info in z.infolist():
        name = info.filename
        if name.startswith('tex/') and name.endswith('.webp'):
            stem = Path(name).stem
            (walk_tex_out / Path(name).name).write_bytes(z.read(name))
            web_textures[stem] = f'./tex/{Path(name).name}'
        elif name in ('sky.hdr.gz', 'tree-lod.json.gz'):
            (walk_out / name).write_bytes(z.read(name))

subprocess.run(
    [
        str(esbuild_bin),
        str(walk_src / 'r2-app.js'),
        '--bundle', '--minify', '--format=iife', '--target=es2020',
        f'--outfile={walk_out / "fp-bundle.js"}',
    ],
    cwd=root,
    check=True,
)

trees = get(walk_src / 'r2-trees-data.json')
walk_payload = 'window.__R2_PAYLOAD__=' + js({
    'modelUrl': '../campus.glb.gz',
    'skyHdrUrl': './sky.hdr.gz',
    'treeLodUrl': './tree-lod.json.gz',
    'textures': web_textures,
    'layout': layout,
    'registration': reg,
    'trees': trees,
}) + ';'

walk_html = (
    read(walk_src / 'template.html')
    .replace('@@STYLES@@', read(walk_src / 'styles.css'))
    .replace('@@PAYLOAD@@', walk_payload)
    .replace('<script>@@BUNDLE@@</script>', '<script src="./fp-bundle.js" defer></script>')
)
(walk_out / 'index.html').write_text(walk_html, encoding='utf8')
(out / 'version.json').write_text(js({'tag': 'v2.1.0', 'sha': os.getenv('GITHUB_SHA', 'local'), 'repository': repo}))
print('Campus viewer v2.1.0:', len(tracks), 'videos;', sum(len(v) for v in tracks), 'shots;', len(model), 'model bytes; walk textures:', len(web_textures))
