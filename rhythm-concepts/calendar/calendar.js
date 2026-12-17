const RC_TODAY='2026-12-17'
const rcWeekdays='一二三四五六日'
const rcTypes={work:'工作',life:'生活',health:'运动',social:'会面'}
const rcThemes={B:'时序',C:'留白',D:'搭子'}
const rcMonthModes=['compact','stacked','details','monthList']
const rcDayModes=['single','multi','agenda']
const rcModes={year:'年',compact:'紧凑',stacked:'叠放',details:'详细信息',monthList:'列表',single:'单日',multi:'多日',agenda:'列表',week:'周'}
const rcPad=n=>String(n).padStart(2,'0')
const rcEsc=x=>String(x??'').replace(/[&<>"']/g,t=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[t]))
const rcTime=m=>`${rcPad(Math.floor(m/60))}:${rcPad(m%60)}`
const rcStamp=d=>Date.parse(d+'T12:00:00Z')
const rcISO=date=>date.toISOString().slice(0,10)
const rcDay=(d,step=0)=>rcISO(new Date(rcStamp(d)+step*86400000))
const rcDayOf=d=>+d.slice(-2)
const rcYr=d=>+d.slice(0,4)
const rcMo=d=>+d.slice(5,7)
const rcWeekday=d=>(new Date(rcStamp(d)).getUTCDay()+6)%7
const rcMonday=d=>rcDay(d,-rcWeekday(d))
const rcFirst=d=>d.slice(0,7)+'-01'
const rcMonth=(d,offset=0)=>rcISO(new Date(Date.UTC(rcYr(d),rcMo(d)-1+offset,1,12)))
const rcDays=d=>rcDayOf(rcDay(rcMonth(d,1),-1))
const rcAt=(first,number)=>rcDay(first,Math.min(rcDays(first),number)-1)
const rcLabel=(d,year=false)=>`${year?rcYr(d)+' 年 ':''}${rcMo(d)} 月 ${rcDayOf(d)} 日`
const rcLong=d=>rcLabel(d)+' · 星期'+rcWeekdays[rcWeekday(d)]
const rcList=(n,fn)=>Array.from({length:n},(_,i)=>fn(i)).join('')
const rcBtn=(a,html,cls='',label='')=>`<button type="button" class="cursor-interaction ${cls}" data-rc="${rcEsc(a)}"${label?` aria-label="${rcEsc(label)}"`:''}>${html}</button>`
const rcIcon=(a,key,label,size=21)=>rcBtn(a,rcI(key,size),'rc-icon',label)
function rcEvents(s,iso){
 return s.items.filter(x=>x.date===iso&&s.visible.includes(x.category)).sort((a,b)=>Number(!!b.allDay)-Number(!!a.allDay)||a.start-b.start)
}
function rcState(){
 return {date:RC_TODAY,mode:'stacked',monthMode:'stacked',dayMode:'single',returnMode:'stacked',
   items:RC_EXAMPLES.map(e=>({...e})),visible:Object.keys(rcTypes),hourPx:82,topHour:13.8,
   popup:'',query:'',theme:'B',single:false}
}
function rcSymbol(mode){
 const line=(x,y,width,height=2)=>`<rect x="${x}" y="${y}" width="${width}" height="${height}" rx="${height/2}" fill="currentColor"/>`
 let marks=''
 switch(mode){
 case 'stacked':case 'compact':case 'details':
   marks=rcList(2,i=>rcList(3,j=>line(1+j*8,3+i*11,6,mode==='details'?5:2.8)+(mode==='stacked'?line(1+j*8,7+i*11,6):'')))
   break
 case 'single':marks=line(2,3,20,4)+line(2,10,20)+line(2,15,20)+line(2,20,20);break
 case 'multi':marks=rcList(2,j=>line(2+j*11,3,9,4)+line(2+j*11,10,9)+line(2+j*11,15,9)+line(2+j*11,20,9));break
 default:marks=rcList(3,i=>line(2,4+i*7,2.8,2.8)+line(8,4+i*7,14,2.5))
 }
 return `<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true">${marks}</svg>`
}
function rcAura(){
 return `<svg class="rc-aurora" viewBox="0 0 156 56" aria-hidden="true">${rcList(25,i=>{
   const r=i/24
   return `<path d="M0 32 C 22 ${52-47*r},38 ${45*r},74 ${25+r*14} S 125 ${-22+88*r},156 25" fill="none" stroke="${i<12?'#65cafa':'#81efcd'}" opacity="${.22+r*.57}" stroke-width=".76"/>`
 })}</svg>`
}
const rcDecor=v=>`<div class="rc-art" aria-hidden="true">${v==='C'?rcAura():v==='D'?rcBuddy:rcLogo(26)}</div>`
function rcHead(s,v){
 const m=s.mode,d=s.date,isDay=rcDayModes.includes(m)
 const caption=m==='week'?rcBtn('rotate',rcI('chevron-left',18,2)+'竖屏','rc-parent'):
   m==='year'?`<div class="rc-toplogo">${rcLogo(25)} Rhythm</div>`:
   rcBtn('up',rcI('chevron-left',21,2.35)+(isDay?rcMo(d)+'月':rcYr(d)+'年'),'rc-parent',isDay?'返回月视图':'返回年视图')
 const pick=rcBtn('views',rcSymbol(m),'rc-icon rc-views'+(s.popup==='views'?' on':''),'切换视图，当前为'+rcModes[m])
 return `<header class="rc-top">${caption}${m==='week'?`<b>${rcLabel(rcMonday(d))} – ${rcLabel(rcDay(rcMonday(d),6))}</b>`:''}
 <div class="rc-tools">${m==='year'?'':m==='week'?rcBtn('today','今天','rc-today'):pick}${rcIcon('search','search','搜索日程',22)}${rcIcon('add','plus','新建日程',26)}</div></header>`
}
const rcDow=()=>`<div class="rc-dow">${rcList(7,i=>`<span>${rcWeekdays[i]}</span>`)}</div>`
function rcBars(items,mode){
 if(!items.length)return ''
 if(mode==='compact'||mode==='monthList')return `<div class="rc-compact">${items.map(e=>`<i class="rc-${e.category}"></i>`).join('')}</div>`
 const max=mode==='details'?4:5
 return `<div class="rc-bars">${items.slice(0,max).map(e=>`<span class="rc-${e.category}">${mode==='details'?rcEsc(e.title):''}</span>`).join('')}${items.length>max?`<small>+${items.length-max}</small>`:''}</div>`
}
function rcCalendarGrid(s,first){
 const offset=rcWeekday(first),count=rcDays(first)
 return `<div class="rc-days">${rcList(Math.ceil((count+offset)/7)*7,i=>{
  const n=i-offset+1
  if(n<=0||n>count)return '<span class="rc-void"></span>'
  const iso=first.slice(0,8)+rcPad(n),arr=rcEvents(s,iso)
  return rcBtn('date:'+iso,`<b>${n}</b>${rcBars(arr,s.mode)}`,
    'rc-cell'+(iso===s.date?' selected':'')+(iso===RC_TODAY?' today':'')+(i%7>=5?' weekend':''),
    rcLong(iso)+(arr.length?'，'+arr.length+' 项日程':'，没有日程'))
 })}</div>`
}
function rcMonthBody(s,v){
 const d=s.date,first=rcFirst(d)
 const title=mo=>`<div class="rc-mast"><h2>${rcMo(mo)}<small>月</small></h2>${rcDecor(v)}</div>`
 if(s.mode==='monthList'){
   return `<div class="rc-sheetmonth" data-nav-area="month">${title(first)}${rcDow()}${rcCalendarGrid(s,first)}</div>
    <div class="rc-picklist rc-vertical"><h3>${rcLong(d)}</h3>${rcRows(rcEvents(s,d))}</div>`
 }
 return `${rcDow()}<div class="rc-roll rc-vertical" data-nav-area="month">${rcList(s.preview?2:9,i=>{
  const mo=rcMonth(d,i-(s.preview?0:4))
  return `<section class="rc-period" data-period="${mo}">${title(mo)}${rcCalendarGrid(s,mo)}</section>`
 })}</div>`
}
function rcYearBody(s,v){
 const y=rcYr(s.date)
 return `<div class="rc-roll rc-vertical" data-nav-area="year">${rcList(s.preview?1:5,index=>{
  const year=y-(s.preview?0:2)+index
  return `<section class="rc-period" data-period="${year}-01-01"><div class="rc-mast"><h2>${year}<small>年</small></h2>${rcDecor(v)}</div>
  <div class="rc-tiles">${rcList(12,j=>{
    const first=year+'-'+rcPad(j+1)+'-01'
    const cells=rcList(rcWeekday(first),()=>'<i></i>')+rcList(rcDays(first),k=>{
     const d=first.slice(0,8)+rcPad(k+1)
     return `<span class="${RC_TODAY===d?'today':d===s.date?'selected':''}">${k+1}</span>`
    })
    return rcBtn('month:'+first,`<b>${j+1}月</b><span class="rc-mini">${cells}</span>`,'rc-tile'+(first===rcFirst(s.date)?' picked':''),`${year}年${j+1}月`)
  })}</div></section>`
 })}</div>`
}
function rcRows(items){
 return items.length?items.map(e=>rcBtn('event:'+e.id,
   `<span class="rc-stamp">${e.allDay?'全天':`${rcTime(e.start)}<small>${rcTime(e.start+e.len)}</small>`}</span>
    <i></i><span class="rc-names"><b>${rcEsc(e.title)}</b>${e.place?`<small>${rcEsc(e.place)}</small>`:''}</span>${rcI('chevron-right',15)}`,'rc-event rc-'+e.category)).join(''):
    '<div class="rc-empty">没有日程</div>'
}
function rcAgenda(s,dates=null){
 const all=dates||[...new Set(s.items.filter(e=>s.visible.includes(e.category)).map(e=>e.date).concat(s.date))].sort()
 return `<div class="rc-vertical rc-agenda" data-nav-area="day">${all.map(d=>`<section data-agenda="${d}"><h3>${rcBtn('openDay:'+d,rcLong(d)+(rcYr(d)!==rcYr(s.date)?'　'+rcYr(d)+' 年':'')+rcI('chevron-right',14),d===RC_TODAY?'is-today':'')}</h3>${rcRows(rcEvents(s,d))}</section>`).join('')}</div>`
}
function rcDayBody(s){
 const d=s.date,isWeek=s.mode==='week',isMulti=s.mode==='multi',start=rcMonday(d)
 if(s.mode==='agenda')return rcAgenda(s.preview?{...s,items:s.items.filter(x=>x.date>=d)}:s)
 const cols=Array.from({length:isWeek?7:isMulti?2:1},(_,i)=>rcDay(isWeek?start:d,i))
 const strip=`<div class="rc-strip" data-nav-area="strip">${rcList(7,i=>{
   const k=rcDay(start,i)
   return rcBtn('pick:'+k,`<small>${rcWeekdays[i]}</small><b>${rcDayOf(k)}</b>`,'rc-day'+(d===k?' selected':'')+(k===RC_TODAY?' today':'')+(isMulti&&cols[1]===k?' second':''),rcLong(k))
 })}</div>`
 const heads=isWeek?'':`<div class="rc-caption ${isMulti?'pair':''}">${cols.map(iso=>`<span>${rcLong(iso)}</span>`).join('')}</div>`
 const anyAllDay=cols.some(k=>rcEvents(s,k).some(x=>x.allDay))
 const allDay=!anyAllDay?'':`<div class="rc-daylong"><label>全天</label>${cols.map(k=>`<div>${rcEvents(s,k).filter(e=>e.allDay).map(e=>rcBtn('event:'+e.id,rcEsc(e.title),'rc-'+e.category)).join('')}</div>`).join('')}</div>`
 return strip+heads+allDay+`<div class="rc-hours" data-nav-area="${isWeek?'week':'day'}">${rcTimeline(s,cols)}</div>`
}
const rcRotation=`<svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="2" y="11" width="16" height="10" rx="2.6"/><path d="M14.8 15v2M22 13a10 10 0 0 0-10-10M15 1l-3 2 3 3"/></svg>`
function rcFoot(s){
 return `<div class="rc-foot">${s.homeControl||''}${rcBtn('today','今天','rc-today')}${rcBtn('filters',rcI('layers',18)+'日历','rc-filter')}${s.mode==='year'?rcBtn('monthView',rcI('calendar',19)+'月视图','rc-turn'):rcBtn('rotate',rcRotation+'横屏','rc-turn','横屏查看整周')}</div>`
}
function rcPopup(s){
 const shade=rcBtn('dismiss','','rc-shade','收起')
 const bar=(title,extra='')=>`<header>${rcBtn('dismiss','取消')}<b>${title}</b>${extra||rcBtn('dismiss','完成')}</header>`
 const modal=body=>shade+`<section class="rc-panel" role="dialog">${body}</section>`
 if(s.popup==='views'){
  const choices=(rcDayModes.includes(s.mode)?rcDayModes:rcMonthModes)
  return shade+`<div class="rc-menu" role="group" aria-label="显示方式">${choices.map(m=>
    rcBtn('mode:'+m,rcSymbol(m)+`<span>${rcModes[m]}</span>`+(m===s.mode?rcI('check',20,2.3):''),m===s.mode?'mark':'')).join('')}</div>`
 }
 if(s.popup==='filters')return modal(`<header><b>日历</b>${rcBtn('dismiss','完成')}</header>`+Object.entries(rcTypes).map(([key,name])=>
  rcBtn('filter:'+key,`<i></i><span>${name}</span>`+(s.visible.includes(key)?rcI('check',20,2.3):''),'rc-filter-row rc-'+key,name+(s.visible.includes(key)?'，已显示':'，已隐藏'))).join(''))
 if(s.popup==='search')return modal(`<header><label>${rcI('search',19)}<input type="search" placeholder="搜索日程" value="${rcEsc(s.query)}" aria-label="搜索日程"></label>${rcBtn('dismiss','取消')}</header><div class="rc-results rc-vertical">${rcFound(s)}</div>`)
 if(s.popup==='event'){
   const ev=s.items.find(x=>x.id===s.eventId)
   return modal(`<header>${rcBtn('dismiss','关闭')}<b>日程</b>${rcBtn('edit','编辑')}</header><div class="rc-info rc-${ev.category}"><small>${rcTypes[ev.category]}</small><h2>${rcEsc(ev.title)}</h2><p>${rcI('calendar',19)}${rcLong(ev.date)}</p><p>${rcI('clock-3',19)}${ev.allDay?'全天':rcTime(ev.start)+' – '+rcTime(ev.start+ev.len)}</p>${ev.place?`<p>${rcI('map-pin',19)}${rcEsc(ev.place)}</p>`:''}</div>`)
 }
 if(s.popup==='edit'){
   const draft=s.draft
   return modal(bar(draft.id?'编辑日程':'新建日程',rcBtn('save','保存'))+
    `<div class="rc-form"><input aria-label="标题" name="title" placeholder="日程标题" maxlength="48" value="${rcEsc(draft.title)}">
    <label>日期<input type="date" name="date" min="1900-01-01" max="2199-12-31" value="${draft.date}"></label>
    <label>全天<input type="checkbox" name="allDay" ${draft.allDay?'checked':''}></label>
    <label class="rc-times" ${draft.allDay?'hidden':''}>时间<input type="time" name="start" value="${rcTime(draft.start)}">至<input type="time" name="end" value="${rcTime(Math.min(1439,draft.start+draft.len))}"></label>
    <label>日历<select name="category">${Object.entries(rcTypes).map(([k,n])=>`<option value="${k}" ${draft.category===k?'selected':''}>${n}</option>`).join('')}</select></label><p role="alert"></p></div>`)
 }
 return ''
}
function rcFound(s){
 const matches=s.items.filter(e=>s.visible.includes(e.category)&&(e.title+' '+(e.place||'')).toLowerCase().includes(s.query.trim().toLowerCase()))
 const ds=[...new Set(matches.map(e=>e.date))].sort()
 const list=s.query?ds:ds.filter(k=>k>=s.date).slice(0,8)
 return list.length?list.map(d=>`<h3>${rcLong(d)}</h3>`+rcRows(matches.filter(e=>e.date===d).sort((a,b)=>a.start-b.start))).join(''):'<div class="rc-empty">没有匹配的日程</div>'
}
function rcPhone(s,v){
 const week=s.mode==='week'
 const main=s.mode==='year'?rcYearBody(s,v):rcMonthModes.includes(s.mode)?rcMonthBody(s,v):rcDayBody(s)
 return `<div class="rc-phone rc-${v} ${week?'rc-wide':''}" data-theme="${v}" data-mode="${s.mode}" data-date="${s.date}" aria-label="${rcThemes[v]}日历">
  <div class="rc-scene" ${s.popup?'inert':''}>${week?'':rcStatus}${rcHead(s,v)}${main}${week?'':rcFoot(s)}</div>
  <div class="rc-pop">${rcPopup(s)}</div></div>`
}
