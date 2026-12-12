const vid=$('flightFilm'), lane=$('lane'), blend=$('blend'), movie=$('sequence'), timeBar=$('timeBar'), trans=$('trans'), clock=$('clock');
const segments=flightData.flat();let segment=segments.at(-1),current=-1,activeSource=0,objectURL='',pending=-1,frameRequest=null,playEpoch=0;
// Render both layers in one callback. A native video overlay can run ahead of the WebGL canvas.
const film=document.createElement('canvas');film.id='filmSurface';film.width=896;film.height=504;
vid.after(film);vid.style.opacity='0';const filmCtx=film.getContext('2d',{alpha:false});
let visibleShot=-1,visibleIndex=-1;
function presentVideo(estimate){
 if(mode!=='flight'||vid.readyState<2||vid.seeking||vid.currentSrc!==objectURL)return;
 let vf=null;
 try{
  if(typeof VideoFrame==='function')try{vf=new VideoFrame(vid)}catch{}
  const pts=vf?vf.timestamp/1e6:estimate;
  if(pts<segment.pts[0]-.0001)return;
  if(!vid.paused && pts>=segment.pts.at(-1)-.0001){finishFlight();return}
  const i=indexAt(pts);
  if(vid.paused&&i!==current)return;
  if(i!==visibleIndex||segment.shot!==visibleShot||film.style.visibility!=='visible'){
   filmCtx.drawImage(vf||vid,0,0,film.width,film.height);
   visibleShot=segment.shot;visibleIndex=i;
   film.dataset.pts=String(pts);film.style.visibility='visible';
  }
  paintFlight(i);
 }finally{vf?.close()}
}
vid.onseeked=()=>presentVideo(vid.currentTime);
vid.onloadeddata=()=>presentVideo(vid.currentTime);
for(let s of segments){const option=new Option(`V${s.source}　${s.label}`,String(s.shot));movie.add(option)}
movie.value=String(segment.shot);
function pauseFlight(){playEpoch++;vid.pause();$('run').textContent='播放';if(frameRequest!=null){if(vid.cancelVideoFrameCallback)vid.cancelVideoFrameCallback(frameRequest);else cancelAnimationFrame(frameRequest);frameRequest=null}}
function paintFlight(i,force=false){
 if(mode!=='flight'||(!force&&current===i))return;
 current=i;timeBar.value=i;const seconds=segment.pts[i],q=segment.pose[i];
 clock.textContent=`${seconds.toFixed(3)} 秒　帧 ${segment.start+i}　·　${i+1} / ${segment.pose.length}`;
 if(!loaded)return;
 let axis=new T.Vector3(...q.slice(0,3)),ang=axis.length(),matrix=new T.Matrix4().makeRotationAxis(axis.normalize(),ang);
 matrix.setPosition(q[3]*fac,q[4]*fac,q[5]*fac).invert().multiply(new T.Matrix4().makeScale(1,-1,-1));
 matrix.decompose(cam.position,cam.quaternion,cam.scale);cam.fov=2*Math.atan(225/q[6])*180/Math.PI;cam.aspect=16/9;cam.zoom=1;cam.updateProjectionMatrix();cam.updateMatrixWorld();frame();
}
function jumpTo(i){i=Math.min(segment.pose.length-1,Math.max(0,i));if(visibleShot!==segment.shot||visibleIndex!==i)film.style.visibility='hidden';
 paintFlight(i,true);const t=segment.pts[i]+.002;if(vid.readyState>0){vid.currentTime=t;pending=-1}else pending=t}
function clipFrom(n){const str=clips[n-1],chunks=[];for(let i=0;i<str.length;i+=262144){const a=atob(str.slice(i,i+262144)),b=new Uint8Array(a.length);for(let j=0;j<a.length;j++)b[j]=a.charCodeAt(j);chunks.push(b)}return URL.createObjectURL(new Blob(chunks,{type:'video/mp4'}))}
function selectFlight(sh){pauseFlight();segment=sh;movie.value=String(sh.shot);current=-1;timeBar.max=sh.pose.length-1;timeBar.value=0;
 if(activeSource!==sh.source){if(objectURL)URL.revokeObjectURL(objectURL);activeSource=sh.source;objectURL=clipFrom(sh.source);vid.src=objectURL;vid.load()}
 vid.playbackRate=Number($('speed').value);jumpTo(0);info(sh.label,`V${sh.source} 原片 ${sh.pts[0].toFixed(3)} 至 ${sh.pts.at(-1).toFixed(3)} 秒。${sh.gateEstimate?'近景机位为估计，遮挡与视差较大。':sh.shot===12?'另查 24 个标记点，按 1280 像素画宽计算，偏差中位数 5.1 像素，最大 50.6 像素。':'相机按航拍特征拟合。'} 左右方向键可逐帧核对。`);
}
function syncStyle(){const m=lane.value,f=Number(blend.value);stage.dataset.layer=m;blend.disabled=!['wipe','blend'].includes(m);film.style.opacity=m==='model'?0:m==='blend'?f/100:1;film.style.clipPath=m==='wipe'?`inset(0 ${100-f}% 0 0)`:'none';trans.style.display=m==='wipe'?'block':'none';trans.style.left=f+'%';$('refBadge').hidden=m==='model'||(m==='wipe'&&f<17);$('modBadge').hidden=m==='ref'||(m==='wipe'&&f>83);}
function indexAt(t){let a=segment.pts,lo=0,hi=a.length;while(lo<hi){let mid=(lo+hi)>>>1;if(a[mid]<=t+.0001)lo=mid+1;else hi=mid}return Math.max(0,lo-1)}
function finishFlight(){pauseFlight();jumpTo(segment.pose.length-1)}
function requestTick(epoch){
 const tick=(t,meta)=>{
  if(epoch!==playEpoch||mode!=='flight'||vid.paused)return;
  frameRequest=null;presentVideo(meta?meta.mediaTime:vid.currentTime);
  if(epoch===playEpoch&&!vid.paused)requestTick(epoch);
 };
 frameRequest=vid.requestVideoFrameCallback?vid.requestVideoFrameCallback(tick):requestAnimationFrame(tick);
}
vid.onloadedmetadata=()=>{if(pending>=0){vid.currentTime=pending;pending=-1}vid.playbackRate=+$('speed').value};
vid.onerror=()=>{if(mode==='flight')info('视频未能解码','请用支持 H.264 的 Edge 或 Chrome 打开，或直接查看同目录下的 MP4 对照。')};vid.onended=()=>{if(mode==='flight'&&vid.ended)finishFlight()};
$('run').onclick=async()=>{
 if(!vid.paused){
  // Freeze the frame the user saw, not a later media clock reading.
  pauseFlight();jumpTo(current>=0?current:indexAt(vid.currentTime));return;
 }
 if(current>=segment.pose.length-1)jumpTo(0);
 const epoch=++playEpoch;
 try{
  await vid.play();
  if(epoch!==playEpoch||mode!=='flight'||vid.paused)return;
  $('run').textContent='暂停';requestTick(epoch);
 }catch(e){if(epoch===playEpoch&&e.name!=='AbortError')info('播放失败','请用 Edge 或 Chrome 打开本地文件。')}
};
function stepFlight(n){pauseFlight();jumpTo(current+n)}
$('prev').onclick=()=>stepFlight(-1);$('next').onclick=()=>stepFlight(1);$('replay').onclick=()=>{pauseFlight();jumpTo(0)};timeBar.oninput=()=>{pauseFlight();jumpTo(+timeBar.value)};movie.onchange=()=>selectFlight(segments.find(s=>s.shot===+movie.value));lane.onchange=syncStyle;blend.oninput=syncStyle;$('speed').onchange=()=>vid.playbackRate=+$('speed').value;
window.addEventListener('keydown',e=>{if(mode!=='flight'||['INPUT','SELECT'].includes(e.target.tagName))return;if(e.key==='ArrowLeft'||e.key==='ArrowRight'){e.preventDefault();stepFlight(e.key==='ArrowLeft'?-1:1)}else if(e.code==='Space'&&e.target.tagName!=='BUTTON'){e.preventDefault();$('run').click()}});
function wipeAt(e){if(mode!=='flight'||lane.value!=='wipe')return;const b=stage.getBoundingClientRect();blend.value=Math.max(0,Math.min(100,100*(e.clientX-b.left)/b.width));syncStyle()}
stage.addEventListener('pointerdown',e=>{if(mode==='flight'&&lane.value==='wipe'){stage.setPointerCapture(e.pointerId);wipeAt(e)}});stage.addEventListener('pointermove',e=>{if(stage.hasPointerCapture(e.pointerId))wipeAt(e)});
function surroundings(){if(!loaded)return;root.getObjectByName('X').visible=mode==='model'?$('outside').checked:true;root.getObjectByName('V').visible=mode==='model'?$('canopy').checked:true;renderer.shadowMap.needsUpdate=true}
$('outside').onchange=()=>{surroundings();frame()};
