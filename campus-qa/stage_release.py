"""Create a small, platform-independent source tree from verified release inputs."""
import hashlib
import json
import shutil
import struct
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont


game = Path('godot-campus')
assets = game / 'assets'
assets.mkdir(exist_ok=True)
for name in ['layout.json', 'registration.json']:
    shutil.copyfile(Path('lab/R2') / name, game / 'data' / name)
shutil.copyfile('lab/R2/航拍相机.json', game / 'data/aerial_tracks.json')
shutil.copyfile('walk-src/r2-trees-data.json', game / 'data/r2-trees-data.json')

# Select output files explicitly. Blender's working directories are never staged.
for filename in ['campus_hq.glb', 'campus_tree_hq.glb', 'interior_room_atlas.png', 'detail_noise.png',
                 'sky_day_2k.jpg', 'sky_night_2k.jpg', 'sky_sunset_2k.jpg']:
    shutil.copyfile(Path('environment') / filename, assets / filename)
for stem in ['campus_vehicles', 'hero_jk_girl', 'hero_languang_girl', 'hero_boy_uniform', 'hero_vice_tommy']:
    shutil.copyfile(Path('characters') / (stem + '.glb'), assets / (stem + '.glb'))


def check_model(path):
    with path.open('rb') as stream:
        magic, version, size, length, kind = struct.unpack('<4sIII4s', stream.read(20))
        assert magic == b'glTF' and version == 2 and path.stat().st_size == size and kind == b'JSON'
        doc = json.loads(stream.read(length))
    names = {node.get('name', '') for node in doc['nodes']}
    assert all('uri' not in item for item in doc.get('images', []) + doc['buffers'])
    if path.name == 'campus_hq.glb':
        assert all(f'Arch_T_Fence_{i}' in names and f'ArchMid_T_Wire_{i}' in names for i in range(7))
        assert {'Arch_T_Exchange', 'Campus_StreetDetails', 'Arch_T_Flags'} <= names
        wire = next(m for m in doc['materials'] if m['name'] == 'Mat_TrackWire')
        assert wire.get('alphaMode') == 'MASK' and wire['doubleSided']
        assert sum(n.startswith('Banner_WS_Pillar_') or n.startswith('Banner_ES_Pillar_') for n in names) == 10
    if path.name.startswith('hero_'):
        assert any(len(s['joints']) >= 14 for s in doc['skins'])
        assert any('skin' in node for node in doc['nodes'])
        assert {'Hips','Head','HairBack','ArmL','ArmR','FootL','FootR','ShinL','ShinR'} <= names
        assert all('WEIGHTS_0' in prim['attributes'] and 'JOINTS_0' in prim['attributes']
                   for node in doc['nodes'] if 'skin' in node
                   for prim in doc['meshes'][node['mesh']]['primitives'])
    print(path.name, len(doc['meshes']), 'meshes', size, 'bytes')


for glb in assets.glob('*.glb'):
    check_model(glb)
assert len(list(assets.glob('*.glb'))) == 7
assert len(list((game / 'audio').glob('*.wav'))) >= 13
for path in game.rglob('*'):
    assert not path.is_symlink()
    assert not any(word in path.name.lower() for word in ('portrait', 'private', 'media_', '.keystore', '.p12', '.jks', '.log'))

# Retain all Chinese labels used by the game, including dynamically built place names.
font = TTFont('/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc', fontNumber=2)
files = [game / 'project.godot', *(game / 'scripts').glob('*.gd'), *(game / 'scenes').glob('*.tscn'),
         *(game / 'data').glob('*.json')]
chars = set(''.join(p.read_text(encoding='utf-8') for p in files))
chars.update(map(chr, range(32, 127)))
chars.update('，。！？；：、（）“”‘’…—《》【】·')
required = {ord(c) for c in chars if '\u3400' <= c <= '\u9fff'}
options = subset.Options()
options.name_IDs = [0, 1, 2, 3, 4, 5, 6, 13, 14]
options.layout_features = ['kern']
sub = subset.Subsetter(options=options)
sub.populate(text=''.join(sorted(chars)))
sub.subset(font)
for rec in font['name'].names:
    names = {1: 'Campus UI SC', 3: 'Campus UI SC Bold', 4: 'Campus UI SC Bold', 6: 'CampusUI-Bold'}
    if rec.nameID in names:
        rec.string = names[rec.nameID].encode(rec.getEncoding())
cff = font['CFF '].cff
cff.fontNames[0] = 'CampusUI-Bold'
cff.topDictIndex[0].FamilyName = 'Campus UI SC'
cff.topDictIndex[0].FullName = 'Campus UI SC Bold'
dest = game / 'fonts/CampusUI.otf'
font.save(dest)
missing = required - TTFont(dest).getBestCmap().keys()
assert required and not missing, sorted(missing)
print(len(required), 'Han characters verified')
with Path('game.sha256').open('w') as out:
    for path in sorted(game.rglob('*')):
        if path.is_file():
            out.write(f'{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.as_posix()}\n')
