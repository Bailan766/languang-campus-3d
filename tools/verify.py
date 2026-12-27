"""Offline structural checks for the static project page (v2.1.0) after `npm run build`."""
from pathlib import Path
import gzip, hashlib, json, struct, subprocess, re
from xml.etree import ElementTree

root = Path(__file__).resolve().parents[1]
out = root / 'dist'
data = root / 'lab/R2'
get = lambda p: json.loads(p.read_text(encoding='utf8'))

if not out.is_dir():
    raise FileNotFoundError('dist does not exist. Run `npm run build` first.')

expected_files = {'index.html', 'version.json', 'viewer.js', 'Three-LICENSE.txt', 'plan.svg', 'campus.glb.gz', '.campus-build'} | {f'cam{i}.jpg' for i in range(4)}
for i in (1, 2, 3):
    expected_files.update([f'v{i}-comparison.mp4', f'reference-v{i}.mp4', f'frame-v{i}.jpg'])
expected_entries = expected_files | {'walk'}
assert {p.name for p in out.iterdir()} == expected_entries, {p.name for p in out.iterdir()} ^ expected_entries

for name in expected_files:
    p = out / name
    assert p.is_file() and p.stat().st_size > 0 and not p.is_symlink(), p

html = (out / 'index.html').read_text(encoding='utf8')
assert '@@' not in html and 'id="watch"' in html and 'viewer.js' in html and 'v2.1.0' in html and './walk/' in html
assert not re.search(r'(?:src|href)=["\']/[^/]', html)
assert len(re.findall('data-tab=', html)) >= 4
ElementTree.parse(out / 'plan.svg')
subprocess.run(['node', '--check', str(out / 'viewer.js')], check=True)

# Verify walk/ v2.1.0 roaming sub-app
walk_dir = out / 'walk'
assert (walk_dir / 'index.html').is_file() and (walk_dir / 'fp-bundle.js').is_file()
assert (walk_dir / 'sky.hdr.gz').is_file() and (walk_dir / 'tree-lod.json.gz').is_file()
walk_html = (walk_dir / 'index.html').read_text(encoding='utf8')
assert '@@' not in walk_html and 'fp-bundle.js' in walk_html and '../campus.glb.gz' in walk_html
subprocess.run(['node', '--check', str(walk_dir / 'fp-bundle.js')], check=True)
tex_files = list((walk_dir / 'tex').glob('*.webp'))
assert len(tex_files) == 16, f'Expected 16 WebP textures, found {len(tex_files)}'

sums = get(root / 'release-inputs.json')
model = gzip.decompress((out / 'campus.glb.gz').read_bytes())
assert hashlib.sha256(model).hexdigest() == sums['languang-r2.glb']
assert model[:4] == b'glTF' and struct.unpack_from('<I', model, 8)[0] == len(model)
scene = json.loads(model[20:20 + struct.unpack_from('<I', model, 12)[0]])
assert len(scene['meshes']) == 24 and not scene.get('images')

tracks = get(data / '航拍相机.json')
allshots = sum(tracks, [])
assert len({s['shot'] for s in allshots}) == 21 and sum(len(s['pose']) for s in allshots) == 5143
for s in allshots:
    assert s['end'] - s['start'] == len(s['pts']) == len(s['pose']) and all(x < y for x, y in zip(s['pts'], s['pts'][1:]))

for film in out.glob('*.mp4'):
    with film.open('rb') as f:
        assert f.read(8)[4:] == b'ftyp'
    if film.name in sums:
        assert hashlib.sha256(film.read_bytes()).hexdigest() == sums[film.name]

print('Verified v2.1.0 output: Overview + 1P/3P Walk sub-app (16 WebP textures, 24 regions, 21 shots, 5143 poses).')
