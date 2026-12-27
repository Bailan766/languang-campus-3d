// Optional local acceptance test: playwright-core 1.51.1, @sparticuz/chromium 133.0.0.
const fs=require('node:fs'),path=require('node:path'),http=require('node:http'),assert=require('node:assert/strict');
const {chromium}=require('playwright-core'),pk=require('@sparticuz/chromium');
const dist=path.resolve(__dirname,'../dist'),prefix='/languang-campus-3d/',requests=[],errors=[],videos=[],frames=[];
const types={js:'text/javascript',html:'text/html; charset=utf-8',mp4:'video/mp4',gz:'application/octet-stream',jpg:'image/jpeg',svg:'image/svg+xml',json:'application/json',webp:'image/webp'};
const server=http.createServer((req,res)=>{
  let pathname;
  try { pathname=new URL(req.url,'http://127.0.0.1').pathname; } catch { res.writeHead(400).end(); return; }
  if(!pathname.startsWith(prefix)){res.writeHead(404).end();return}
  let file;
  try { file=decodeURIComponent(pathname.slice(prefix.length)||'index.html'); } catch { res.writeHead(400).end(); return; }
  const parts=file.split('/');
  if(!parts.every(part=>part&&/^[\w.\-]+$/.test(part))||parts.some(part=>part.startsWith('.'))){res.writeHead(404).end();return}
  const p=path.join(dist,...parts);
  if(!fs.existsSync(p)||!fs.statSync(p).isFile()){res.writeHead(404).end();return}
  requests.push(file);const size=fs.statSync(p).size,range=/^bytes=(\d+)-(\d*)$/.exec(req.headers.range||''),start=range?+range[1]:0,end=range?.[2]?+range[2]:size-1;
  if(start>=size||end>=size||start>end){res.writeHead(416).end();return}
  const headers={'content-type':types[file.split('.').pop()]||'text/plain','content-length':end-start+1,'accept-ranges':'bytes'};
  if(range)headers['content-range']=`bytes ${start}-${end}/${size}`;
  res.writeHead(range?206:200,headers);const s=fs.createReadStream(p,{start,end});res.on('close',()=>s.destroy());s.pipe(res);
});
(async()=>{
 await new Promise(r=>server.listen(0,'127.0.0.1',r));const url=`http://127.0.0.1:${server.address().port}${prefix}`;let browser,pg;
 try{
  browser=await chromium.launch({args:pk.args,executablePath:await pk.executablePath(),headless:true});pg=await browser.newPage({viewport:{width:1366,height:850}});pg.setDefaultTimeout(55000);
  pg.on('pageerror',e=>{errors.push(e.message);console.log(e.message)});pg.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+r.url())});
  const snap=n=>pg.screenshot({path:n+'.jpg',quality:88});
  await pg.goto(url);await pg.waitForSelector('[data-ok="1"]');assert.equal(await pg.locator('#dest option').count(),19);assert(!requests.some(s=>s.endsWith('.mp4')));const initial=[...requests];await snap('desktop');
  await pg.selectOption('#dest','A');await pg.click('#top');await pg.click('#home');await pg.click('[data-tab=flight]');assert.equal(await pg.locator('#sequence option').count(),21);
  for(const shot of [12,1,5]){
   await pg.selectOption('#sequence',String(shot));await pg.evaluate(()=>document.querySelector('#next').click());
   await pg.waitForFunction(()=>{const v=document.querySelector('#flightFilm');return !v.seeking&&v.readyState>=2&&document.querySelector('#filmSurface').style.visibility==='visible'});
   const state=await pg.evaluate(()=>{const v=document.querySelector('#flightFilm'),f=new VideoFrame(v);const value={pos:audit.flight(),video:f.timestamp,display:Math.round(+document.querySelector('#filmSurface').dataset.pts*1e6),width:v.videoWidth};f.close();return value});
   assert.deepEqual(state.pos,[shot,1]);assert.equal(state.video,state.display);assert.equal(state.width,896);frames.push(state);
  }
  await pg.click('#watch');
  for(const n of [2,1,3]){
   await pg.click(`[data-film="${n}"]`);await pg.waitForFunction(n=>{const v=document.getElementById('screen');return v.currentSrc.endsWith(`v${n}-comparison.mp4`)&&v.readyState>=2&&v.currentTime>.04},n);
   const info=await pg.evaluate(()=>{const v=document.getElementById('screen');v.pause();v.currentTime=v.duration*.64;return [v.videoWidth,v.videoHeight,v.duration]});assert.equal(info[0],1920);assert.equal(info[1],596);videos.push(info);await pg.waitForFunction(()=>!document.getElementById('screen').seeking);
  }
  await snap('theater');await pg.click('#dismiss');await pg.click('[data-tab=frame]');await pg.selectOption('#shot','1');await pg.waitForFunction(()=>document.getElementById('image').naturalWidth===1280);
  await pg.click('[data-tab=map]');await pg.waitForFunction(()=>document.getElementById('mapimg').naturalWidth>1200);await snap('plan');await pg.click('[data-tab=model]');
  for(const width of [390,320]){await pg.setViewportSize({width,height:844});await pg.waitForTimeout(300);await snap('mobile'+width);assert(await pg.evaluate(()=>document.documentElement.scrollWidth<=innerWidth));assert(await pg.locator('#watch').isVisible())}
  assert.deepEqual(errors,[]);const result={testedOnLocalhost:true,subpath:prefix,initial,videoOnFirstLoad:false,frames,videos,errors,viewports:[1366,390,320]};console.log(result);fs.writeFileSync('web-qa.json',JSON.stringify(result,null,2));
 }catch(e){if(pg){console.log(await pg.evaluate(()=>[document.body.dataset.mode,document.getElementById('note').textContent,window.audit?.flight(),document.querySelector('#flightFilm')?.currentSrc]));await pg.screenshot({path:'failure.jpg'})}throw e}finally{if(browser)await browser.close();server.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
