import {build} from 'esbuild';
import {chromium} from 'playwright';
import {readFileSync,writeFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
import assert from 'node:assert/strict';
const text = p => readFileSync(p,'utf8');
const result = await build({entryPoints:['viewer/app.js'],bundle:true,format:'iife',write:false,minify:true,legalComments:'inline'});
const js = result.outputFiles[0].text.replace(/<\/script/gi,'<\\/script');
const encoded = readFileSync('dist/Schooldays.glb').toString('base64');
const license = text('node_modules/three/LICENSE');
const html = text('viewer/template.html').replace('__MODEL_B64__',()=>encoded).replace('__BUNDLE__',()=>js).replace('</head>',()=>`<!-- ${license} -->\n</head>`);
writeFileSync('dist/Studio.html',html);
const browser=await chromium.launch({headless:true,args:['--use-angle=swiftshader','--enable-unsafe-swiftshader']});
try {
 const page=await browser.newPage({viewport:{width:1240,height:1170},offline:true});
 const errors=[];
 page.on('pageerror',e=>{errors.push(e.message);console.error(e)});
 page.on('console',msg=>{if(msg.type()==='error'){errors.push(msg.text());console.error(msg.text())}});
 await page.goto(pathToFileURL('dist/Studio.html').href,{timeout:90000});
 await page.waitForFunction(()=>window.studio!=null,undefined,{timeout:90000});
 const web=await page.evaluate(()=>{
  const report={triangles:0,meshes:0,normals:0,cutouts:0,low:Infinity,high:-Infinity,canvas:[studio.canvas.width,studio.canvas.height]};
  studio.model.traverse(m=>{
   if(!m.isMesh)return;
   const g=m.geometry;report.meshes++;report.triangles+=(g.index?.count??g.attributes.position.count)/3;
   if(m.material.normalMap)report.normals++;
   if(m.material.alphaTest>0||m.material.transparent)report.cutouts++;
   g.computeBoundingBox();const b=g.boundingBox.clone().applyMatrix4(m.matrixWorld);
   report.low=Math.min(report.low,b.min.y);report.high=Math.max(report.high,b.max.y);
  });return report;
 });
 web.browser=browser.version();console.log(web);assert.equal(web.triangles,JSON.parse(text('dist/native.json')).triangles);
 assert(web.high>1.56 && web.high<1.7 && Math.abs(web.low)<.035 && web.normals>0);
 const snap=async(name,angle,mode='face')=>{
  const image=await page.evaluate(([a,m])=>{studio.view(a,m);return studio.canvas.toDataURL('image/png').split(',')[1]},[angle,mode]);
  writeFileSync('dist/'+name+'.png',Buffer.from(image,'base64'));
 };
 await page.screenshot({path:'dist/Viewer.png'});
 for(const [name,a] of [['Front',0],['Left',-35],['Right',35],['Profile',90],['Far',135],['Back',180],['LeftProfile',-90]]) await snap(name,a);
 for(const [name,a] of [['Full',0],['FullSide',90],['FullBack',180]])await snap(name,a,'full');
 await snap('Shoulders',0,'portrait');await snap('Uniform',0,'half');
 await page.click('[data-look="clay"]');await snap('Clay',35);await snap('ClayFront',0);
 await page.click('[data-look="source"]');
 for(const pass of ['albedo','normalOff']){
  await page.evaluate(p=>studio.inspect(p),pass);
  await snap(pass,0);await snap(pass+'Uniform',0,'half');
 }
 await page.click('[data-look="source"]');await page.click('#reset');
 await page.setViewportSize({width:390,height:844});await page.click('[data-angle="-35"]');
 assert.equal(await page.getAttribute('[data-angle="-35"]','aria-pressed'),'true');
 await page.screenshot({path:'dist/Mobile.png'});
 writeFileSync('dist/web.json',JSON.stringify({...web,errors},null,2));
 assert.deepEqual(errors,[]);assert(web.cutouts>0,'Lost fiber transparency');
} finally { await browser.close() }
