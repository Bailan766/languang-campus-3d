// Only the selected film is requested. Browser range requests go to the Pages origin.
const theater=$('cinema'),screenPlayer=$('screen');
let choice=3,rememberedAt=0;
const details=['','左为实景，右为模型。开场淡入的 11 帧没有对应机位。','校门机位为估计。7 段转场没有单一机位，右侧留空。','17.817 秒起，从主楼拉远至全校。'];
function selectFilm(n){
  choice=n;rememberedAt=0;
  screenPlayer.pause();screenPlayer.src=`./v${n}-comparison.mp4`;
  $('downloadFilm').href=screenPlayer.src;$('filmHint').textContent=details[n];
  document.querySelectorAll('[data-film]').forEach(b=>b.setAttribute('aria-pressed',String(+b.dataset.film===n)));
  screenPlayer.play().catch(e=>{if(e.name==='NotAllowedError')$('filmHint').textContent='按视频中的播放键开始。'});
}
$('watch').onclick=()=>{
  if(!vid.paused){pauseFlight();jumpTo(Math.max(0,current))}
  theater.showModal();
  const want=mode==='flight'?segment.source:choice;
  if(!screenPlayer.getAttribute('src')||choice!==want)selectFilm(want);
  else {screenPlayer.currentTime=rememberedAt;screenPlayer.play().catch(()=>{})}
};
$('dismiss').onclick=()=>theater.close();
theater.addEventListener('close',()=>{rememberedAt=screenPlayer.currentTime;screenPlayer.pause();$('watch').focus()});
screenPlayer.addEventListener('error',()=>{$('filmHint').textContent='当前环境无法播放，请下载视频后观看。'});
for(const b of document.querySelectorAll('[data-film]'))b.onclick=()=>selectFilm(+b.dataset.film);
window.addEventListener('keydown',e=>{if(theater.open)e.stopImmediatePropagation()},{capture:true});
