const rcRoot=document.getElementById('rc-studio')
const rcSmall=matchMedia('(max-width:940px)')
const rcLow=matchMedia('(max-height:560px) and (orientation:landscape)')
const rcFind=q=>rcRoot.querySelector(q)
rcFind('#rc-logo').innerHTML=rcLogo(27)+'Rhythm<small>日历视图</small>'
rcFind('[data-rc="move:-1"]').innerHTML=rcI('chevron-left',16)
rcFind('[data-rc="move:1"]').innerHTML=rcI('chevron-right',16)
const rcApp=connectCalendar(rcRoot,{
 maxHeight(s){
  const offset=rcLow.matches?48:rcSmall.matches?(innerWidth<=670&&innerHeight<=740?122:154):(s.single||s.mode==='week')?156:184
  return Math.max(s.mode==='week'?255:440,innerHeight-offset)
 },
 layout(s){
  const wide=s.mode==='week',one=wide||rcSmall.matches||s.single
  rcRoot.classList.toggle('solo',one)
  rcRoot.classList.toggle('wide',wide)
  rcRoot.querySelectorAll('[data-card]').forEach(section=>section.hidden=one&&section.dataset.card!==s.theme)
  rcRoot.querySelectorAll('nav button').forEach(b=>b.setAttribute('aria-pressed',b.dataset.rc===(one?'theme:'+s.theme:'compare')))
  const orientation=rcFind('.rc-orient')
  orientation.hidden=s.mode==='year'
  orientation.innerHTML=rcRotation+(wide?'转回竖屏':'模拟横屏')
  orientation.setAttribute('aria-label',wide?'转回竖屏':'模拟横屏')
 },
 update(s,caption){
   rcFind('#rc-state').textContent=caption
   rcFind('#rc-cue').textContent=({
    year:'点月份进入月历，上下滚动可跨年。',
    monthList:'点日期切换下方日程。点右上角视图按钮切换显示方式。',
    week:'左右滑动切换周，转回竖屏保留原来的视图。',
    agenda:'上下滚动浏览日程。点日期进入单日时间轴。'
   })[s.mode]||(rcMonthModes.includes(s.mode)?'点日期进入日视图，点左上角年份返回年历。右上角可切换显示方式。':'左右滑动换日，点左上角月份返回月历。右上角可切换显示方式。')
 }
})
rcSmall.addEventListener('change',()=>rcApp.render())
