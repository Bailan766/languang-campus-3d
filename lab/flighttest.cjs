// Run against the actual self-contained, offline build, not the dev sources.
const fs=require('fs'), path=require('path'),crypto=require('crypto'),assert=require('node:assert/strict');
const pk=require('@sparticuz/chromium'),{chromium}=require('playwright-core'),{pathToFileURL}=require('url');
const file=path.resolve(process.env.VIEW_HTML||'R2/全校三维预览.html'),quick=process.argv.includes('--quick');
const hash=p=>crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex');
const shots=JSON.parse(fs.readFileSync('R2/航拍相机.json')).flat(),fac=JSON.parse(fs.readFileSync('R2/layout.json')).uniformScale;
function reference(s,i){
 const q=s.pose[i],a=Math.hypot(...q.slice(0,3)),[x,y,z]=q.slice(0,3).map(v=>v/a),u=Math.sin(a),c=Math.cos(a),v=1-c;
 return [c+v*x*x,v*x*y-u*z,v*x*z+u*y,q[3]*fac,-(v*x*y+u*z),-(c+v*y*y),-(v*y*z-u*x),-q[4]*fac,-(v*x*z-u*y),-(v*y*z+u*x),-(c+v*z*z),-q[5]*fac];
}
(async()=>{
 const b=await chromium.launch({args:pk.args,executablePath:await pk.executablePath(),headless:true});let pg;
 const errors=[],records=[],timings=[],ends=[],restarts=[],layers=[],observed=[];
 try{
 pg=await b.newPage({viewport:{width:1250,height:950}});pg.setDefaultNavigationTimeout(90000);pg.setDefaultTimeout(22000);
 pg.on('pageerror',e=>errors.push(String(e)));pg.on('console',m=>{if(m.type()==='error')errors.push(m.text())});
 await pg.context().setOffline(true);await pg.goto(pathToFileURL(file).href);await pg.waitForSelector('[data-ok="1"]');await pg.click('[data-tab=flight]');
 const ready=()=>pg.waitForFunction(()=>{const v=document.querySelector('video');return v.readyState>=2&&!v.seeking&&v.paused&&(document.body.dataset.mode!=='flight'||document.querySelector('#filmSurface')?.style.visibility==='visible')});
 const still=()=>pg.evaluate(()=>{
  const v=document.querySelector('video'),f=new VideoFrame(v),decoded=f.timestamp/1e6;f.close();
  const m=audit.cam.matrixWorldInverse.elements,surf=document.querySelector('#filmSurface');
  if(!surf||surf.style.visibility!=='visible'||Math.abs(+surf.dataset.pts-decoded)>.00001)throw Error('displayed canvas not locked to the paused video '+surf?.dataset.pts+' vs '+decoded);
  return {pos:audit.flight(),t:v.currentTime,decoded,w:v.videoWidth,clock:document.querySelector('#clock').value,index:+document.querySelector('#timeBar').value,cam:[0,4,8,12,1,5,9,13,2,6,10,14].map(i=>m[i]),focal:225/Math.tan(audit.cam.fov*Math.PI/360),rate:v.playbackRate};
 });
 const check=async(s,i,op)=>{
  await ready();const z=await still();if(i==null)i=z.pos[1]; const pts=s.pts[i];
  const entry={shot:s.shot,op,sourceFrame:s.start+i,pts,decoded:z.decoded,seekOffsetMs:+((z.t-pts)*1000).toFixed(4),rate:z.rate};
  if(op==='pause'||op==='restart')console.log(JSON.stringify(entry));
  assert.deepEqual(z.pos,[s.shot,i]);assert.equal(z.index,i);assert(z.clock.includes(`帧 ${s.start+i}　`));assert.equal(z.w,896);
  assert(Math.abs(z.decoded-pts)<.00001,'decoded frame mismatch '+JSON.stringify(entry));
  assert(z.t>=pts-.00001&&z.t<=pts+.004,'not locked inside target frame '+JSON.stringify(entry));
  const ref=reference(s,i);assert(Math.max(...z.cam.map((x,j)=>Math.abs(x-ref[j])))<1e-5,'WebGL camera does not match pose');assert(Math.abs(z.focal-s.pose[i][6])<1e-5);
  records.push(entry);return entry;
 };
 const choose=async s=>{await pg.selectOption('#sequence',String(s.shot));await ready()};
 const seek=async n=>{await pg.locator('#timeBar').evaluate((el,val)=>{el.value=String(val);el.dispatchEvent(new Event('input'))},n);await ready()};
 const click=async id=>pg.locator('#'+id).evaluate(el=>el.click());
 const pauseSample=async(s,op='pause')=>{
  // Pause in the page at the first eligible presented frame. A slow software GPU
  // can finish an entire short shot before a second host-side click is dispatched.
  const seen=await pg.evaluate(()=>new Promise((resolve,reject)=>{
   const surf=document.querySelector('#filmSurface'),v=document.querySelector('video'),btn=document.querySelector('#run');
   const timer=setTimeout(()=>{watch.disconnect();reject(new Error('no advancing video frame '+audit.flight()))},18000);
   const watch=new MutationObserver(()=>{
    const [shot,i]=audit.flight();if(v.paused||i<3)return;
    const m=audit.cam.matrixWorldInverse.elements;
    const data={shot,i,display:+surf.dataset.pts,cam:[0,4,8,12,1,5,9,13,2,6,10,14].map(j=>m[j])};
    clearTimeout(timer);watch.disconnect();btn.click();resolve(data);
   });watch.observe(surf,{attributes:true,attributeFilter:['data-pts']});btn.click();
  }));
  assert.equal(seen.shot,s.shot);assert(Math.abs(s.pts[seen.i]-seen.display)<.00001);
  const target=reference(s,seen.i);assert(Math.max(...seen.cam.map((x,j)=>Math.abs(x-target[j])))<1e-5);
  observed.push({shot:seen.shot,i:seen.i,pts:seen.display});const sample=await check(s,seen.i,op);
  assert(sample.sourceFrame>s.start&&sample.sourceFrame<s.end-1,'play did not progress normally');
  (op==='pause'?timings:restarts).push(sample);
 };
 const selected=shots.at(-1);await check(selected,0,'default');
 if(!quick)await pg.screenshot({path:'flight1.jpg',quality:91});
 for(const s of (quick?shots.filter(s=>[1,5,12].includes(s.shot)):shots)){
  await choose(s);await check(s,0,'start');
  if(!quick){await click('next');await check(s,1,'next');await click('prev');await check(s,0,'previous');await pg.locator('#timeBar').press('End');await check(s,s.pose.length-1,'end');await click('replay');await check(s,0,'rewind')}
  await pauseSample(s);
  if(!quick&&[1,5,12].includes(s.shot)){
   await seek(s.pose.length-7);await click('run');await pg.waitForFunction(()=>document.querySelector('video').paused&&audit.flight()[1]===+document.querySelector('#timeBar').max);
   ends.push(await check(s,s.pose.length-1,'autoEnd'));await pauseSample(s,'restart');
  }
 }
 if(quick){assert(!errors.length,JSON.stringify(errors));console.log('Smoke PASS',records.length);return}
 const irregular=shots.find(s=>s.shot===18);await choose(irregular);
 for(const i of [1399,1400,1401,1402]){await seek(i-irregular.start);await check(irregular,i-irregular.start,'nonUniformPTS')}
 for(const speed of ['.25','.5','1']){
  await pg.selectOption('#speed',speed);await choose(selected);await pauseSample(selected);assert.equal(timings.at(-1).rate,+speed);
 }
 await pg.evaluate(()=>{const sel=document.querySelector('#sequence');for(const id of [1,5,12,2,13,12]){sel.value=id;sel.dispatchEvent(new Event('change'))}});await check(selected,0,'rapidSwitch');
 await pg.evaluate(()=>{const r=document.querySelector('#run');r.click();r.click();document.querySelector('#next').click()});await pg.waitForTimeout(350);await check(selected,1,'rapidToggleStep');
 await pg.keyboard.press('ArrowRight');await check(selected,2,'keyForward');await pg.keyboard.press('ArrowLeft');await check(selected,1,'keyBack');
 await seek(519);await check(selected,519,'slider');
 for(const m of ['blend','model','ref','wipe']){await pg.selectOption('#lane',m);assert.equal(await pg.locator('#stage').getAttribute('data-layer'),m);layers.push(m);if(m==='blend')await pg.screenshot({path:'flight2.jpg',quality:90})}
 await pg.setViewportSize({width:390,height:844});await pg.waitForTimeout(250);await pg.screenshot({path:'flight3.jpg'});const overflow=await pg.evaluate(()=>document.body.scrollWidth>innerWidth);
 await click('run');await pg.waitForFunction(()=>!document.querySelector('video').paused);await pg.click('[data-tab=model]');await ready();await pg.check('#outside');await pg.uncheck('#outside');
 assert(!overflow);assert(!errors.length,JSON.stringify(errors));assert.equal(shots.length,21);
 const result={offline:true,htmlSHA256:hash(file),shots:shots.map(s=>s.shot),errors,overflow,displayModes:layers,checks:records.length,decodedPTSMethod:'VideoFrame(HTMLVideoElement).timestamp, independent camera matrix and FOV checks',maxDecodedDeltaMicroseconds:Math.round(1e6*Math.max(...records.map(x=>Math.abs(x.decoded-x.pts)))),playAndPause:timings,automaticEnd:ends,restart:restarts,observed,records};
 fs.writeFileSync('R2/flight-test.json',JSON.stringify(result,null,2));console.log('PASS',result.checks,'checks, max decoded delta (us)',result.maxDecodedDeltaMicroseconds);
 }catch(e){if(pg){console.log(await pg.evaluate(()=>[document.querySelector('video')?.error?.message,document.querySelector('#note')?.textContent,window.audit?.flight()]));await pg.screenshot({path:'fail.jpg'})}throw e}finally{await b.close()}
})().catch(e=>{console.error(e);process.exit(1)});
