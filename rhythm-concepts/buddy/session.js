// Each direct entry is a complete sample. In-product navigation uses the same session.
const calendarExamples={
 year:['year'],month:['stacked'],compact:['compact'],monthMenu:['stacked','views'],details:['details'],monthList:['monthList'],
 dayMenu:['single','views'],day:['single'],multi:['multi'],agenda:['agenda'],calSearch:['single','search'],filters:['stacked','filters'],
 newEvent:['single','edit'],calEvent:['single','event'],editEvent:['single','edit'],week:['week']
}
const calPage=m=>m==='single'?'day':m==='stacked'?'month':m
const isCalendar=k=>Object.hasOwn(calendarExamples,k)
const nextDate=rcDay(RC_TODAY,1)
const homeAction=rcBtn('exit',I('chevron-left',17,2.2)+'搭子','rc-exit','回到搭子首页')
const activeKey=(s,c)=>{
 if(isCalendar(s.k)){
  if(c.popup==='views')return rcMonthModes.includes(c.mode)?'monthMenu':'dayMenu'
  if(c.popup==='edit')return c.draft?.id?'editEvent':'newEvent'
  return ({event:'calEvent',search:'calSearch',filters:'filters'})[c.popup]||calPage(c.mode)
 }
 if(s.k==='home'&&s.quiet)return 'quiet'
 if(s.k==='privacy'&&s.confirm)return 'erase'
 return s.k
}
// Calendar rows reference the same tasks that power the ticket and the planner.
function populateCalendar(s,c){
 const eventFromTask=(t,date)=>({
   id:'task-'+t.id,taskId:t.id,date,title:t.title,start:t.start,len:t.len,done:t.done,
   category:t.category||'work',place:t.place??(t.pin?t.info:'')
 })
 c.items=s.others.concat(
   s.tasks.filter(t=>!t.deleted).map(t=>eventFromTask(t,RC_TODAY)),
   s.tomorrow.filter(t=>!t.deleted).map(t=>eventFromTask(t,nextDate)))
}
function acceptEvent(s,ev,c){
 s.others=s.others.filter(x=>x.id!==ev.id)
 if(ev.taskId!=null)s.tomorrow=s.tomorrow.filter(x=>x.id!==ev.taskId)
 if((ev.date===RC_TODAY||ev.date===nextDate)&&!ev.allDay){
   const id=ev.taskId??Math.max(3,...s.tasks.map(t=>t.id),...s.tomorrow.map(t=>t.id))+1
   const task={...ev,id,info:ev.place||'来自日历',icon:'calendar-days',pin:true,tomorrow:ev.date===nextDate}
   // A task rescheduled to tomorrow can have a deleted counterpart today.
   const target=task.tomorrow?s.tomorrow:s.tasks
   const old=target.find(t=>t.id===id)
   if(old)Object.assign(old,task,{deleted:false})
   else target.push(task)
 }else s.others.push({...ev,taskId:null})
 s.rollback=null
 sync(s)
 populateCalendar(s,c)
}
function buddySample(k='home'){
 const s=initial('D',k==='quiet'?'home':k==='erase'?'privacy':k)
 s.integrated=true
 s.quiet=k==='quiet'
 s.confirm=k==='erase'
 if(k==='empty')s.day=27
 const c=Object.assign(rcState(),{theme:'D',homeControl:homeAction})
 const seeds=c.items.filter(x=>x.date===RC_TODAY)
 s.tasks.forEach((t,i)=>Object.assign(t,{category:seeds[i].category,place:seeds[i].place}))
 // Morning mail is an unscheduled example until the voice preview is confirmed.
 s.others=c.items.filter(x=>x.date!==RC_TODAY&&x.date!==nextDate&&x.date!=='2026-12-27')
 s.tomorrow=c.items.filter(x=>x.date===nextDate&&x.id!=='1043').map((x,i)=>({...x,id:4+i,tomorrow:true,pin:true,icon:'calendar-days'}))
 if(k==='applied')s.rollback.tomorrow=structuredClone(s.tomorrow)
 populateCalendar(s,c)
 if(isCalendar(k)){
   const [mode,popup='']=calendarExamples[k]
   Object.assign(c,{mode,popup})
   if(rcMonthModes.includes(mode))c.monthMode=mode
   if(rcDayModes.includes(mode))c.dayMode=mode
   if(mode==='week')Object.assign(c,{returnMode:'single',portraitPx:82,portraitHour:13.8,topHour:13.7,hourPx:54})
   if(k==='calEvent'||k==='editEvent'){
     const event=c.items.find(t=>t.id==='1037')
     Object.assign(c,{eventId:event.id,draft:{...event},date:event.date})
   }
   if(k==='calSearch')c.query='面试'
   if(k==='newEvent')c.draft={date:RC_TODAY,title:'给朋友打电话',start:1200,len:30,category:'social'}
   s.k=calPage(mode)
 }
 return {s,c}
}
function appScreen(s){
 const page=activeKey(s,null)
 const inner=signature.includes(s.k)?viewD(s.k,s):auxiliary(s)
 return `<div class="phone vD" data-version="D" aria-label="${catalog[page].name}">${statusbar}<div class="display" data-screen="${page}">${inner}</div></div>`
}
function frame(k){
 const {s,c}=buddySample(k)
 c.preview=true
 const layout=isCalendar(k)?`<div class="rc-board" inert>${rcPhone(c,'D')}</div>`:appScreen(s).replace('class="phone vD"','class="phone vD" inert')
 // Static boards show the same 24-hour values as the calendar on any device locale.
 return layout.replace(/<input [^>]*type="(time|date)"[^>]*value="([0-9:\-]+)"[^>]*>/g,(_,type,val)=>
    `<span class="bd-value">${type==='date'?rcLabel(val,true):val}</span>`)
}
function mountBuddy(host,config={}){
 let s,c,calendar,timeout,ticker
 const current=()=>activeKey(s,c)
 const get=selector=>host.querySelector(selector)
 const announce=()=>{
   const page=current()
   host.dataset.active=page
   config.change?.(page)
 }
 const updateCalendar=()=>{
   s.k=calPage(c.mode)
   announce()
 }
 function clearToast(){
   get('.notify')?.remove()
   s.alerts=s.toast=''
 }
 function toast(){
   const msg=s.alerts||s.toast
   if(!msg)return
   const box=get('.rc-phone,.phone')
   box.insertAdjacentHTML('beforeend',`<div role="status" class="notify">${esc(msg)}${s.rollback&&s.toast?btn('undo','撤销'):ib('hide','x','关闭提示','',16)}</div>`)
   clearTimeout(timeout)
   timeout=setTimeout(clearToast,4200)
 }
 function handleCalendar(raw){
   if(raw==='exit'){command('home');return true}
   if(raw.startsWith('event:')){
     const ev=c.items.find(x=>x.id===raw.slice(6))
     if(ev?.date===RC_TODAY&&ev.taskId!=null){
       c.popup=''
       command('task:'+ev.taskId)
       return true
     }
   }
   return false
 }
 function show(){
   calendar?.dispose()
   calendar=null
   clearTimeout(timeout)
   if(isCalendar(s.k)){
     populateCalendar(s,c)
     host.innerHTML='<div class="bd-calendar"><div data-board="D"></div></div>'
     calendar=connectCalendar(get('.bd-calendar'),{
       state:c,inline:!!config.inline,embedded:true,handle:handleCalendar,
       eventSaved:(ev,dates)=>acceptEvent(s,ev,dates),popupChanged:updateCalendar,update:updateCalendar
     })
   }else{
     host.innerHTML=appScreen(s)
     announce()
   }
   toast()
 }
 function openDay(date,minutes){
   c.date=date
   c.popup=''
   c.mode=c.dayMode='single'
   c.hourPx=c.portraitPx||82
   c.topHour=minutes!=null?Math.max(0,minutes/60-1.35):date===RC_TODAY?13.8:8
   s.k='day'
 }
 function command(raw){
   const last=s.k
   const top=get('.x-body')?.scrollTop
   const op=raw.split(':')[0]
   if(op==='hide'){clearToast();return}
   if(last==='welcome'&&op==='permissions'){
     act(s,raw)
     s.firstVisit=true
   }else if(s.firstVisit&&last==='permissions'&&op==='home'){
     s.firstVisit=false
     s.day=27
     act(s,'empty')
   }else if(last==='empty'&&(op==='capture'||op==='month')){
     c.date='2026-12-'+pad(s.day)
     c.mode=c.monthMode='stacked'
     c.popup=op==='capture'?'edit':''
     c.draft={date:c.date,title:'',start:600,len:45,category:'life'}
     s.k='month'
     s.day=17
   }else if(last==='home'&&op==='day'){
     c.popup=''
     s.k=calPage(c.mode)
   }else{
     const before=s.task
     act(s,raw)
     if(op==='back'&&isCalendar(s.k)){
       c.popup=''
       s.k=calPage(c.mode)
     }else if(s.k==='month'&&op==='month'){
       c.popup=''
       c.mode=c.monthMode
     }else if(s.k==='tomorrow'||raw==='day:18'){
       openDay(nextDate,s.plan.after.start)
     }else if(s.k==='day'&&!['back','toggle'].includes(op)){
       const start=op==='saveCapture'?s.captureStart:last==='applied'?s.plan.after.start:op==='complete'?before?.start:undefined
       openDay(RC_TODAY,start)
     }
   }
   show()
   if(last===s.k&&top&&get('.x-body'))get('.x-body').scrollTop=top
 }
 function load(k){
   ;({s,c}=buddySample(Object.hasOwn(catalog,k)?k:'home'))
   if(['focus','rest'].includes(s.k))s.runTo=Date.now()+s.remain*1000
   show()
 }
 host.addEventListener('click',e=>{
   const b=e.target.closest('[data-do]')
   if(b)command(b.dataset.do)
 })
 host.addEventListener('input',e=>{
   const el=e.target,key=el.dataset.field
   if(!key)return
   const [group,field]=key.split('.'),target=field?s[group]:s,prop=field||group
   target[prop]=el.type==='number'?el.valueAsNumber:el.type==='time'&&['start','end'].includes(prop)?fromClock(el.value):el.value
   if(key==='query')get('.x-results').innerHTML=results(s)
   if(key==='openAt'||key==='closeAt')get('.x-band strong').textContent=s.openAt+' – '+s.closeAt
 })
 ticker=setInterval(()=>{
   if(!s?.runTo||!['focus','rest'].includes(s.k))return
   sync(s)
   if(!s.remain)command(s.kind==='rest'?'stopTimer':'finish')
   else if(get('[data-timer]'))get('[data-timer]').textContent=s.timerText
 },320)
 return {load,current,command,calendar:()=>calendar,dispose(){clearInterval(ticker);clearTimeout(timeout);calendar?.dispose()}}
}
