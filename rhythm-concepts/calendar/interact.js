function connectCalendar(root,options={}){
 const s=options.state||rcState()
 const inMonth=()=>rcMonthModes.includes(s.mode)
 const inDay=()=>rcDayModes.includes(s.mode)
 const phones=()=>Array.from(root.querySelectorAll('.rc-phone'))
 const holders=Array.from(root.querySelectorAll('[data-board]'))
 const all=selector=>Array.from(root.querySelectorAll(selector))
 const portrait=()=>s.mode!=='week'
 const getModeName=()=>s.mode==='year'?'年视图':s.mode==='week'?'周视图':(inMonth()?'月视图':'日视图')+' · '+rcModes[s.mode]
 const physical=matchMedia('(orientation:landscape) and (max-height:590px) and (pointer:coarse)')
 const clamp=(a,min,max)=>Math.max(min,Math.min(max,a))
 let pending,navGesture,blockTap=0,initializing=false,scrollOwner=null,wheelTime=0
 function preserve(){
   options.save?.({date:s.date,mode:s.mode,theme:s.theme,monthMode:s.monthMode,dayMode:s.dayMode,returnMode:s.returnMode,topHour:s.topHour,hourPx:s.hourPx,portraitHour:s.portraitHour,portraitPx:s.portraitPx,visible:s.visible})
 }
 function restore(pref){
   if(!pref||typeof pref!=='object')return
   if(/^\d{4}-\d\d-\d\d$/.test(pref.date)&&Number.isFinite(rcStamp(pref.date))&&rcYr(pref.date)>1000&&rcYr(pref.date)<9900)s.date=pref.date
   if(Object.hasOwn(rcModes,pref.mode))s.mode=pref.mode
   if(Object.hasOwn(rcThemes,pref.theme))s.theme=pref.theme
   if(rcMonthModes.includes(pref.monthMode))s.monthMode=pref.monthMode
   if(rcDayModes.includes(pref.dayMode))s.dayMode=pref.dayMode
   if(Object.hasOwn(rcModes,pref.returnMode)&&pref.returnMode!=='week')s.returnMode=pref.returnMode
   if(Number.isFinite(pref.topHour))s.topHour=clamp(pref.topHour,0,23)
   if(Number.isFinite(pref.hourPx))s.hourPx=clamp(pref.hourPx,50,142)
   if(Number.isFinite(pref.portraitPx))s.portraitPx=clamp(pref.portraitPx,50,142)
   if(Number.isFinite(pref.portraitHour))s.portraitHour=clamp(pref.portraitHour,0,23)
   if(Array.isArray(pref.visible))s.visible=pref.visible.filter(k=>Object.hasOwn(rcTypes,k))
 }
 function layout(){
   options.layout?.(s)
   if(options.embedded)return
   for(const slot of holders){
     const outerWidth=slot.parentElement.clientWidth
     const w=portrait()?390:816,h=portrait()?820:390
     const limit=options.inline?Math.min(outerWidth-8,portrait()?336:810):outerWidth-10
     const available=options.inline?h:options.maxHeight?.(s)??h
     const scale=Math.max(.25,Math.min(1,limit/w,available/h))
     if(outerWidth){
       slot.style.setProperty('--rc-zoom',scale)
       slot.style.width=w*scale+'px';slot.style.height=h*scale+'px'
     }
   }
 }
 function applyPositions(phone,drift=null){
   const roll=phone.querySelector('.rc-roll')
   if(roll){
     const anchor=s.mode==='year'?rcYr(s.date)+'-01-01':rcFirst(s.date)
     const key=roll.querySelector('[data-period="'+anchor+'"]')
     const cell=key?.querySelector('.rc-cell.selected')
     const reveal=cell?Math.max(0,cell.offsetTop+cell.offsetHeight+8-roll.clientHeight):0
     roll.scrollTop=(key?.offsetTop||0)+(drift??reveal)
   }
   const clock=phone.querySelector('.rc-time-scroll')
   if(clock)clock.scrollTop=s.topHour*s.hourPx
   const agenda=phone.querySelector('.rc-agenda')
   if(agenda){
     const key=agenda.querySelector('[data-agenda="'+s.date+'"]')
     agenda.scrollTop=key?.offsetTop||0
   }
 }
 function render({motion=false,drift=null,origin=null}={}){
   clearTimeout(pending)
   scrollOwner=null
   initializing=true
   layout()
   for(const holder of holders){
     holder.innerHTML=rcPhone(s,holder.dataset.board)
     const phone=holder.firstElementChild
     if(phone.clientWidth){
       applyPositions(phone,drift)
       phone.dataset.ready='yes'
     }
     if(motion){
       const body=phone.querySelector('.rc-scene')
       if(origin)body.style.transformOrigin=origin
       body.classList.add('rc-in')
     }
   }
   if(s.popup)pop()
   requestAnimationFrame(()=>{initializing=false})
   options.update?.(s,getModeName())
 }
 function pop(){
   for(const phone of phones()){
     phone.querySelector('.rc-scene').inert=Boolean(s.popup)
     phone.querySelector('.rc-pop').innerHTML=rcPopup(s)
     phone.querySelector('.rc-views')?.classList.toggle('on',s.popup==='views')
   }
   const active=phones().find(el=>el.offsetWidth&&el.dataset.theme===s.theme)||phones().find(el=>el.offsetWidth)
   active?.querySelector('.rc-panel input:not([type="checkbox"])')?.focus({preventScroll:true})
   options.popupChanged?.(s)
 }
 function changeMode(m){
   if(rcMonthModes.includes(m))s.monthMode=m
   if(rcDayModes.includes(m))s.dayMode=m
   s.mode=m
 }
 function focusTime(){
   const first=rcEvents(s,s.date).find(x=>!x.allDay)
   s.topHour=s.date===RC_TODAY?13.8:first?Math.max(0,first.start/60-.6):8
   if(s.mode==='week'&&rcMonday(s.date)===rcMonday(RC_TODAY))s.topHour=13.7
 }
 function rotate(){
   if(!portrait()){
     changeMode(s.returnMode)
     s.topHour=s.portraitHour??13.8
     s.hourPx=s.portraitPx??82
   }else{
     s.portraitHour=s.topHour
     s.portraitPx=s.hourPx
     s.returnMode=s.mode
     s.mode='week'
     s.hourPx=54
     focusTime()
   }
 }
 function saveEvent(){
   const form=all('.rc-form').find(el=>el.closest('.rc-phone').dataset.theme===s.theme&&el.offsetWidth)||all('.rc-form').find(el=>el.offsetWidth)
   if(!form)return false
   const val=n=>form.querySelector('[name="'+n+'"]').value
   const toMinutes=n=>val(n)?Number(val(n).split(':')[0])*60+Number(val(n).split(':')[1]):NaN
   const title=val('title').trim(),date=val('date'),category=val('category')
   const allDay=form.querySelector('[name=allDay]').checked,start=allDay?0:toMinutes('start'),len=allDay?1440:toMinutes('end')-start
   if(!title||!date||date<'1900-01-01'||date>'2199-12-31'||!Number.isFinite(len)||len<=0){
     form.querySelector('p').textContent='请填写标题、日期，并确认结束时间晚于开始时间。'
     return false
   }
   const id=s.draft.id||String(Date.now())
   const event={...s.draft,title,date,category,start,len,allDay,id}
   s.items=s.items.filter(x=>x.id!==id).concat(event)
   options.eventSaved?.(event,s)
   if(!s.visible.includes(category))s.visible.push(category)
   s.date=date;s.topHour=Math.max(0,start/60-1)
   return true
 }
 function action(raw,source=null){
   if(options.handle?.(raw,s))return
   const [op,arg]=raw.split(':')
   const phone=source?.closest('.rc-phone')
   if(phone)s.theme=phone.dataset.theme
   const box=phone?.getBoundingClientRect(), hit=source?.getBoundingClientRect()
   const origin=box&&hit?`${(hit.left+hit.width/2-box.left)/box.width*100}% ${(hit.top+hit.height/2-box.top)/box.height*100}%`:null
   const old=s.mode
   const wasPopup=s.popup
   s.popup=''
   switch(op){
    case 'up':changeMode(inMonth()?'year':s.monthMode);break
    case 'month':s.date=rcAt(arg,rcDayOf(s.date));changeMode(s.monthMode);break
    case 'date':s.date=arg;if(s.mode!=='monthList'){changeMode(s.dayMode);focusTime()}break
    case 'monthView':changeMode(s.monthMode);break
    case 'openDay':s.date=arg;changeMode('single');focusTime();break
    case 'pick':s.date=arg;if(s.mode==='week'){s.returnMode='single';s.portraitHour=s.topHour}else if(s.mode==='single')focusTime();break
    case 'views':case 'filters':case 'search':s.query='';s.popup=op;pop();return
    case 'filter':s.visible=s.visible.includes(arg)?s.visible.filter(v=>v!==arg):s.visible.concat(arg);s.popup='filters';break
    case 'mode':changeMode(arg);if(inDay()&&old==='agenda')focusTime();break
    case 'goto':
      if(arg==='week'){if(portrait())rotate()}
      else{changeMode(arg);if(inDay())focusTime()}
      break
    case 'today':s.date=RC_TODAY;focusTime();break
    case 'rotate':rotate();break
    case 'event':s.popup='event';s.eventId=arg;pop();return
    case 'edit':s.draft={...s.items.find(e=>e.id===s.eventId)};s.popup='edit';pop();return
    case 'add':s.draft={date:s.date,title:'',start:s.date===RC_TODAY?960:540,len:60,category:'work'};s.popup='edit';pop();return
    case 'save':if(!saveEvent()){s.popup=wasPopup;return}break
    case 'dismiss':pop();return
    case 'move':{
      const step=Number(arg)
      if(s.mode==='year'||inMonth())s.date=rcAt(rcMonth(s.date,step*(s.mode==='year'?12:1)),rcDayOf(s.date))
      else s.date=rcDay(s.date,step*(s.mode==='week'?7:1))
      break
    }
    case 'shiftWeek':s.date=rcDay(s.date,Number(arg)*7);break
    case 'theme':s.theme=arg;s.single=true;break
    case 'compare':s.single=false;break
    default:return
   }
   render({motion:old!==s.mode||['move','today','shiftWeek'].includes(op),origin})
   preserve()
 }
 function follow(scroll){
   if(initializing||!scroll.isConnected)return
   if(scrollOwner&&scroll!==scrollOwner)return
   scrollOwner=scroll
   const name=['rc-roll','rc-time-scroll','rc-picklist','rc-agenda'].find(c=>scroll.classList.contains(c))
   if(!name){scrollOwner=null;return}
   const offset=scroll.scrollTop
   if(offset<0){scrollOwner=null;return}
   // Month cards and lists use different vertical spacing in each theme.
   // Align the nearest date header, not the absolute distance from the first page.
   const pages=name==='rc-roll'||name==='rc-agenda'?Array.from(scroll.children):[]
   const index=pages.findLastIndex(el=>el.offsetTop<=offset+1)
   const section=pages[index]
   all('.'+name).forEach(other=>{
     if(other===scroll||!other.clientHeight)return
     const anchor=other.children[index]
     const next=section&&anchor?anchor.offsetTop+offset-section.offsetTop:offset
     if(Math.abs(other.scrollTop-next)>1)other.scrollTop=next
   })
   if(name==='rc-time-scroll')s.topHour=offset/s.hourPx
   if(section){
       const period=section.dataset.period
       if(period){
         const target=s.mode==='year'?rcMonth(period,rcMo(s.date)-1):period
         if(rcFirst(s.date)!==target){
           s.date=rcAt(target,rcDayOf(s.date))
           phones().forEach(p=>{
            p.dataset.date=s.date
            const up=p.querySelector('.rc-parent')
            if(up)up.lastChild.textContent=rcYr(s.date)+'年'
            p.querySelectorAll('.rc-cell.selected,.rc-mini .selected,.rc-tile.picked').forEach(e=>e.classList.remove('selected','picked'))
            p.querySelector('[data-rc="date:'+s.date+'"]')?.classList.add('selected')
            const tile=p.querySelector('[data-rc="month:'+target+'"]')
            tile?.classList.add('picked')
            tile?.querySelectorAll('.rc-mini>span')[rcDayOf(s.date)-1]?.classList.add('selected')
           })
         }
       }else if(section.dataset.agenda){
         s.date=section.dataset.agenda
         phones().forEach(p=>{p.dataset.date=s.date;p.querySelector('.rc-parent').lastChild.textContent=rcMo(s.date)+'月'})
       }
   }
   clearTimeout(pending)
   pending=setTimeout(()=>{
     scrollOwner=null
     if(section&&name==='rc-roll'&&(!section.previousElementSibling||!section.nextElementSibling?.nextElementSibling)){
       render({drift:scroll.scrollTop-section.offsetTop})
     }
     options.update?.(s,getModeName())
     preserve()
   },165)
 }
 function zoom(direction){
   if(inMonth()){
     if(s.mode==='monthList')return
     const index=rcMonthModes.indexOf(s.mode)
     const next=rcMonthModes[clamp(index+direction,0,2)]
     if(s.mode!==next)action('mode:'+next)
   }else if(s.mode==='single'||s.mode==='multi'||s.mode==='week'){
     const viewport=all('.rc-time-scroll').find(node=>node.clientHeight)
     const old=s.hourPx
     s.hourPx=clamp(s.hourPx+direction*16,50,142)
     s.topHour=Math.max(0,s.topHour+((viewport?.clientHeight??450)/2)*(1/old-1/s.hourPx))
     render();preserve()
   }
 }
 root.addEventListener('click',e=>{
   if(Date.now()<blockTap&&e.detail>0){e.preventDefault();return}
   const hit=e.target.closest('[data-rc]')
   if(hit)action(hit.dataset.rc,hit)
 })
 root.addEventListener('input',e=>{
   const input=e.target,phone=input.closest('.rc-phone')
   if(!phone)return
   s.theme=phone.dataset.theme
   if(input.type==='search'){
     s.query=input.value
     all('.rc-results').forEach(el=>el.innerHTML=rcFound(s))
   }
   if(input.name==='allDay')all('.rc-times').forEach(el=>el.hidden=input.checked)
   if(input.name||input.type==='search')all('.rc-panel input,.rc-panel select').forEach(x=>{
     if(x!==input&&x.name===input.name){if(input.type==='checkbox')x.checked=input.checked;else x.value=input.value}
   })
 })
 root.addEventListener('scroll',e=>{if(e.target.matches?.('.rc-roll,.rc-agenda,.rc-time-scroll,.rc-picklist'))follow(e.target)},true)
 root.addEventListener('pointerdown',e=>{
   const area=e.target.closest('[data-nav-area]')
   if(!area||e.button!==0||!e.isPrimary)return
   scrollOwner=null
   const scroll=area.querySelector('.rc-time-scroll')||area
   navGesture={x:e.clientX,y:e.clientY,area,type:area.dataset.navArea,id:e.pointerId,scroll,top:scroll.scrollTop,mouse:e.pointerType==='mouse'}
 })
 root.addEventListener('pointermove',e=>{
   if(!navGesture||e.pointerId!==navGesture.id)return
   const g=navGesture,dx=e.clientX-g.x,dy=e.clientY-g.y
   if(g.mouse&&Math.abs(dy)>5&&Math.abs(dy)>Math.abs(dx)){
    const z=g.area.getBoundingClientRect().width/g.area.offsetWidth
    g.scroll.scrollTop=g.top-dy/z;g.drag=true
    blockTap=Date.now()+200
   }
 })
 root.addEventListener('pointerup',e=>{
   if(!navGesture||navGesture.id!==e.pointerId)return
   const g=navGesture,dx=e.clientX-g.x,dy=e.clientY-g.y
   navGesture=null
   if(g.area.classList.contains('rc-sheetmonth')&&Math.abs(dy)>36&&Math.abs(dy)>Math.abs(dx)){
    blockTap=Date.now()+260
    action('move:'+(dy<0?1:-1))
   }else if(Math.abs(dx)>36&&Math.abs(dx)>Math.abs(dy)*1.28){
    blockTap=Date.now()+260
    action((g.type==='strip'?'shiftWeek:':'move:')+(dx<0?1:-1))
   }else if(g.drag)blockTap=Date.now()+180
 })
 root.addEventListener('pointercancel',()=>{navGesture=null})
 let pinch=0
 const distance=t=>Math.hypot(t[0].clientX-t[1].clientX,t[0].clientY-t[1].clientY)
 root.addEventListener('touchstart',e=>{
   if(e.touches.length===2&&e.target.closest('.rc-scene')){pinch=distance(e.touches);navGesture=null}
 },{passive:true})
 root.addEventListener('touchmove',e=>{
   if(!pinch||e.touches.length!==2)return
   if(e.cancelable)e.preventDefault()
   const diff=distance(e.touches)-pinch
   if(Math.abs(diff)>30){pinch=distance(e.touches);zoom(Math.sign(diff));blockTap=Date.now()+280}
 },{passive:false})
 root.addEventListener('touchend',()=>{pinch=0},{passive:true})
 root.addEventListener('wheel',e=>{
   if(!e.target.closest('[data-nav-area]')||s.popup)return
   const sheet=e.target.closest('.rc-sheetmonth')
   if(e.ctrlKey||sheet||Math.abs(e.deltaX)>Math.abs(e.deltaY)*1.4){
    e.preventDefault()
    if(Date.now()-wheelTime<210)return
    if(e.ctrlKey&&e.deltaY)zoom(Math.sign(-e.deltaY))
    else if(sheet&&Math.abs(e.deltaY)>Math.max(7,Math.abs(e.deltaX)))action('move:'+Math.sign(e.deltaY))
    else if(Math.abs(e.deltaX)>7)action('move:'+Math.sign(e.deltaX))
    else return
    wheelTime=Date.now()
   }
 },{passive:false})
 const keyboard=e=>{
   if(!root.getClientRects().length)return
   if(e.key==='Escape'&&s.popup){action('dismiss');return}
   if(s.popup||e.target.matches('input,textarea,select')||e.metaKey||e.ctrlKey||e.altKey)return
   if(e.key==='ArrowLeft'||e.key==='ArrowRight'){e.preventDefault();action('move:'+(e.key==='ArrowLeft'?-1:1))}
   if(e.key==='t'||e.key==='T')action('today')
   if(e.key==='+'||e.key==='=')zoom(1)
   if(e.key==='-')zoom(-1)
 }
 const keyTarget=options.inline?root:document
 keyTarget.addEventListener('keydown',keyboard)
 function turn(){
  if(!options.inline&&root.getClientRects().length&&physical.matches===portrait()&&s.mode!=='year'&&!s.popup)action('rotate')
 }
 physical.addEventListener('change',turn)
 window.addEventListener('resize',layout)
 const watch=new ResizeObserver(entries=>{
  layout()
  for(const entry of entries){
   const p=entry.target.querySelector('.rc-phone')
   if(!p)continue
   if(!p.clientWidth)delete p.dataset.ready
   else if(!p.dataset.ready){applyPositions(p);p.dataset.ready='yes'}
  }
 })
 if(!options.embedded)holders.forEach(h=>watch.observe(h.parentElement))
 restore(options.start)
 if(!options.inline&&physical.matches&&portrait()&&s.mode!=='year'&&!s.popup)rotate()
 render()
 function dispose(){
   clearTimeout(pending)
   watch.disconnect()
   physical.removeEventListener('change',turn)
   window.removeEventListener('resize',layout)
   keyTarget.removeEventListener('keydown',keyboard)
 }
 return {state:s,action,render,layout,dispose,restore(pref){restore(pref);render()}}
}
