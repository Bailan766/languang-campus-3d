from pathlib import Path
import base64, json, sys, subprocess,shutil,os
P=Path(__file__).resolve().parent;O=P/'R2';lib=Path(os.environ.get('MODULES',str(P.parent/'node_modules')));pkg=P/'viewer.js';subprocess.run([str(lib/'.bin/esbuild'),str(P/'preview.js'),'--bundle','--minify','--outfile='+str(pkg)],env=dict(os.environ,NODE_PATH=str(lib)),check=True)
def b64(f):return base64.b64encode(f.read_bytes()).decode()
def jpg(f):return 'data:image/jpeg;base64,'+b64(f)
c=json.loads((O/'cameras.json').read_text());l=json.loads((O/'layout.json').read_text());refs=[jpg(P/'input'/('video_'+v['name']+'s.jpg')) for v in c['views']];stills=[jpg(P/f'cam{i}.jpg') for i in range(4)] if (P/'cam3.jpg').exists() else ['']*4
var='const '+','.join(k+'='+json.dumps(v,ensure_ascii=False,separators=(',',':')) for k,v in dict(cameras=c,layout=l,model=b64(O/'蓝光中学_全校R2.glb'),refs=refs,stills=stills).items())+';'
html=(P/'shell.html').read_text().replace('@@MAP@@',jpg(O/'卫星图与全校轮廓.jpg')).replace('@@VARS@@',var).replace('@@BUNDLE@@',pkg.read_text().replace('</script>','<\\/script>'))
(O/'全校三维预览.html').write_text(html,encoding='utf8');shutil.copyfile(lib/'three/LICENSE',O/'Three-LICENSE.txt')
