const tasksInitial=[
 {id:0,title:'产品经理面试',start:870,len:60,icon:'video',done:true,pin:true,info:'线上会议'},
 {id:1,title:'整理面试笔记',start:960,len:30,icon:'notebook-pen',info:'先写下一个自己答得好的问题。'},
 {id:2,title:'产品周会',start:1020,len:45,icon:'users',pin:true,info:'会议室 A'},
 {id:3,title:'沿河慢跑',start:1110,len:40,icon:'footprints',info:'滨江步道 · 从南门出发'}
]
const sampleSentence='今晚八点读书半小时，明早提醒我回邮件。'
const memoryExample='先讲结论，再举例，回答清楚多了。'
const asTimer=n=>pad(Math.floor(n/60))+':'+pad(n%60)
const initial=(v,k='home')=>{
 const s={v,k,id:1,day:17,monthDay:17,tasks:structuredClone(tasksInitial),tomorrow:[],backlog:['给小林回邮件','取快递'],history:[],
 notes:[{text:memoryExample,when:'昨天 16:40'},{text:'慢跑结束时刻意放慢了脚步，回家后还有精力看书。',when:'周二 19:20'},{text:'清早把提纲写完，一整天都轻松了。',when:'周一 10:15'}],
 asked:false,quiet:false,remember:true,buffer:15,record:true,notify:true,calendar:true,smart:true,checkIn:true,protectedLunch:true,
 openAt:'09:00',closeAt:'21:00',muteAt:'22:00',wakeAt:'08:00', reminder:10,
 timerText:k==='rest'?'05:00':k==='paused'?'18:42':'25:00',kind:k==='rest'?'rest':'focus',remain:k==='rest'?300:k==='paused'?1122:1500,runTo:0,minutes:25,
 captureTitle:'读书',captureStart:1200,captureLen:30,second:true,fromText:false,transcript:sampleSentence,typed:'',draft:k==='note'?memoryExample:'',query:'',tag:'全部',memo:0,actual:25,reflection:'',selected:0,prior:1,stage:false,confirm:false,alerts:'',snooze:15}
 s.frames=[]
 s.plan={before:{...s.tasks[1]},after:{...s.tasks[1],start:975}}
 s.edit={...s.tasks[1],priority:1}
 s.candidate={title:s.captureTitle,start:s.captureStart,len:s.captureLen}
 s.start=s.tasks[1].start+30;s.end=s.start+s.tasks[1].len
 s.savedHours=hoursSnapshot(s)
 if(k==='applied'){backup(s);s.tasks[1].start=975;s.asked=true}
 if(k==='saved'){s.notes.unshift({text:memoryExample,when:'今天 15:30'});s.notes.splice(1,1)}
 if(k==='error')s.typed='今晚八点读书半小时'
 if(k==='custom')s.snooze=30
 if(k==='empty'||k==='tomorrow')s.day=18
 if(k==='tomorrow')s.tomorrow.push({id:4,title:'给小林回邮件',icon:'send',start:540,len:15,tomorrow:true})
 if(k==='tomorrowPreview')s.plan.after={...s.tasks[1],start:540,tomorrow:true}
 if(k==='conflict')setConflict(s,{...s.tasks[1],start:1020},s.tasks[2])
 sync(s)
 return s
}
function hoursSnapshot(s){
 return {openAt:s.openAt,closeAt:s.closeAt,protectedLunch:s.protectedLunch,smart:s.smart}
}
function sync(s){
 const existing=s.tasks.filter(t=>!t.deleted)
 s.next=(s.upcoming=s.tasks.filter(t=>!t.done&&!t.deleted&&t.start>=930).sort((a,b)=>a.start-b.start))[0]
 s.task=existing.find(t=>t.id===s.id)||s.next||existing[0]||null
 s.id=s.task?.id??null
 if(!['focus','rest'].includes(s.k))s.runTo=0
 if(s.runTo)s.remain=Math.max(0,Math.ceil((s.runTo-Date.now())/1000))
 s.timerText=asTimer(s.remain)
}
function backup(s){
 const {tasks,backlog,tomorrow,notes,remember,asked,buffer}=s
 s.rollback=structuredClone({tasks,backlog,tomorrow,notes,remember:s.previousRemember??remember,asked,buffer,id:s.id})
}
function clash(s,t){
 return (t.tomorrow?s.tomorrow:s.tasks).filter(x=>!x.deleted&&x.id!==t.id).find(x=>x.start<t.start+t.len&&x.start+x.len>t.start)
}
function available(s,t){
 let start=t.start,busy
 while(true){
   if(s.protectedLunch&&!t.pin&&start<780&&start+t.len>720)start=780
   busy=clash(s,{...t,start})
   if(!busy)break
   start=busy.start+busy.len+5
 }
 return {...t,start}
}
function setConflict(s,t,block){
 s.attempt=t;s.block=block
 s.plan.after=available(s,t)
}
const fromClock=v=>Number(v.slice(0,2))*60+Number(v.slice(3,5))
function makeTimer(s,rest=false){
 s.kind=rest?'rest':'focus'
 s.remain=(rest?5:Math.min(25,s.task.len))*60
 s.runTo=Date.now()+s.remain*1000
}
function act(s,raw){
 const [op,part]=raw.split(':'),num=Number(part),t=s.task
 s.alerts='';s.toast=''
 // Context is captured before the destination changes the selected item or date.
 const from={day:s.day,id:s.id,monthDay:s.monthDay}
 if(['plan','conflict','custom'].includes(s.k))Object.assign(from,structuredClone({plan:s.plan,attempt:s.attempt,block:s.block,start:s.start,end:s.end}))
 const resetNavigation=()=>{s.history=[];s.frames=[]}
 const discardPreference=()=>{
   if(s.previousRemember!=null){s.remember=s.previousRemember;delete s.previousRemember}
 }
 const goto=(k,replace=false)=>{
   if(k==='home'){resetNavigation();s.day=17;discardPreference()}
   else if(!replace&&s.k!==k){s.history.push(s.k);s.frames.push(from)}
   if(k==='hours'&&s.k!=='hours')s.savedHours=hoursSnapshot(s)
   if((k==='capture'||k==='listening')&&s.day!==17){
     s.day=17;s.toast='将添加到今天 · 12 月 17 日'
   }
   s.k=k;s.confirm=false
 }
 const back=()=>{
   const prev=s.history.pop()
   if(s.k==='hours')Object.assign(s,s.savedHours)
   if(!['plan','conflict','custom'].includes(prev))discardPreference()
   Object.assign(s,s.frames.pop()||{})
   goto(prev||'home',true)
 }
 const replaceForm=destination=>{
   if(s.history.at(-1)===destination){s.history.pop();s.frames.pop()}
   goto(destination,true)
 }
 const say=txt=>{s.toast=txt}
 const warn=txt=>{s.alerts=txt}
 const propose=(x,start,meta={})=>{
  if(!x||x.pin||x.deleted||x.done){say('请选择一项可调整的任务');return}
  const after={...x,start}
  if(!Number.isFinite(start)||start<0||start+after.len>1440){warn('请选择当天内的时间');return}
  s.plan={before:{...x},after,...meta}
  const collision=clash(s,after)
  if(collision){setConflict(s,after,collision);goto('conflict')}
  else goto('plan')
 }
 const setDraft=()=>{s.edit={...t,priority:t.priority??1}}
 const taskId=()=>Math.max(...s.tasks.map(a=>a.id),...s.tomorrow.map(a=>a.id),3)+1
 const moveTo=k=>{resetNavigation();if(k==='day')s.day=17;goto(k,true)}
 const restore=()=>{if(s.rollback){Object.assign(s,s.rollback);s.rollback=null;delete s.previousRemember;moveTo('day');say('已撤销上次更改')}else back()}
 const inWindow=x=>x.start>=fromClock(s.openAt)&&x.start+x.len<=fromClock(s.closeAt)
 const saveCapture=()=>{
   const task={id:taskId(),icon:'book-open',title:s.captureTitle,start:s.captureStart,len:s.captureLen,info:'快速添加',pin:true}
   const second={id:task.id+1,icon:'send',title:'给小林回邮件',start:540,len:15,info:'明早提醒',tomorrow:true}
   if(s.captureStart+task.len>1440){say('时间超出今天，请修改');return}
   const collision=clash(s,task)
   if(collision){s.plan={before:null,after:task,second:s.second?second:null,source:'capture'};setConflict(s,task,collision);goto('conflict');return}
   backup(s);s.tasks.push(task);if(s.second)s.tomorrow.push(available(s,second))
   s.id=task.id;s.day=17;moveTo('day');say(s.second?'已加入今天和明天的日程':'已加入今天的日程')
 }
 switch(op){
 case 'back': back();break
 case 'skipPerm':s.notify=s.calendar=s.record=false;goto('home');break
 case 'undo':restore();break
 case 'home':goto('home');break
 case 'toggle':
   if(part==='remember'){
     if(s.k==='plan')s.previousRemember??=s.remember
     else s.rollback=null
   }
   s[part]=!s[part];break
 case 'task':
   if(!s.tasks.some(x=>x.id===num&&!x.deleted)){say('这项任务已移除');break}
   s.id=num;goto('detail');break
 case 'day':
   s.day=num||17
   if(s.day===17)goto('day')
   else if(s.day===18&&s.tomorrow.length)goto('tomorrow')
   else goto('empty')
   break
 case 'month':s.monthDay=s.day;goto('month');break
 case 'date':s.monthDay=num;break
 case 'pick':{
  if(!s.smart){say('请先在可安排时段中开启灵活排程');break}
  if(!s.backlog[num]){say('这项任务已安排');break}
  const after=available(s,{id:taskId(),title:s.backlog[num],start:Math.max(930,fromClock(s.openAt)),len:s.backlog[num].includes('邮件')?15:10,icon:'inbox',info:'从待安排中选取'})
  if(!inWindow(after)){say('今天的可安排时段已满');break}
  s.plan={before:null,after,index:num};goto('plan');break
 }
 case 'plan':case 'tired':{
  if(!s.smart){say('请先在可安排时段中开启灵活排程');break}
  const x=s.upcoming.find(a=>!a.pin)
  if(x){
    const start=Math.max(fromClock(s.openAt),x.start+(s.remember?s.buffer:15))
    if(!inWindow(available(s,{...x,start}))){say('今天的可安排时段已满');break}
    s.id=x.id;propose(x,start,{response:true})
  }
  else{say('今天没有可以移动的安排')}
  break
 }
 case 'later':s.asked=true;goto('home');say('今天先不问了');break
 case 'edit':setDraft();goto('edit');break
 case 'priority':s.edit.priority=num;break
 case 'fix':s.edit.pin=!s.edit.pin;break
 case 'saveEdit':{
  const e=s.edit
  if(!e.title.trim()||!Number.isFinite(e.start)||!e.len||e.len<5||e.len>360||e.start+e.len>1440){warn('请检查标题、时间和时长');break}
  const block=clash(s,e)
  if(block){s.plan={before:{...t},after:{...e},manual:true};setConflict(s,{...e},block);goto('conflict');break}
  backup(s);Object.assign(t,e);replaceForm('detail');say('已保存修改');break
 }
 case 'doDelete':backup(s);t.deleted=true;if(t.id===0)s.asked=true;s.runTo=0;moveTo('day');say('已移除任务');break
 case 'reopen':backup(s);t.done=false;if(t.id===0)s.asked=true;goto('detail');say('任务已恢复');break
 case 'laterBy':{
   if(!t||t.pin||t.done){say('固定或已完成的日程不能自动改期');break}
   if(part==='tomorrow'){
    const after=available(s,{...t,start:Math.max(540,fromClock(s.openAt)),tomorrow:true})
    if(!inWindow(after)){say('明天的可安排时段已满');break}
    s.plan={before:{...t},after}
    goto('tomorrowPreview')
   }else propose(t,part==='tonight'?Math.max(t.start+15,1140):t.start+num)
   break
 }
 case 'custom':{
  const item=s.k==='conflict'?s.plan.after:t
  s.customId=item.id;s.start=item.start+(s.k==='conflict'?0:30);s.end=s.start+item.len;goto('custom');break
 }
 case 'customApply':{
   if(!Number.isFinite(s.start)||!Number.isFinite(s.end)||s.start<0||s.end<=s.start||s.end>1440){warn('结束时间要晚于开始时间');break}
   const prior=s.history.at(-1)==='conflict'
   const item=prior?s.plan.after:t
   const after={...item,start:s.start,len:s.end-s.start}
   if(prior)s.plan.after=after
   else s.plan={before:{...item},after}
   const block=clash(s,after)
   if(block){setConflict(s,after,block);goto('conflict')}else goto('plan');break
 }
 case 'conflict':{
   const block=s.tasks.find(t=>t.pin&&!t.done&&!t.deleted&&t.id!==s.plan.after.id)
   if(!block){say('没有其他固定会议');break}
   setConflict(s,{...s.plan.after,start:block.start},block);goto('conflict');break
 }
 case 'applyPlan':{
   const {before,after,index,second,manual}=s.plan
   const target=before&&s.tasks.find(x=>!x.deleted&&x.id===before.id)
   if(before&&!target){say('这项任务已移除');break}
   if(after.start<0||after.start+after.len>1440||clash(s,after)){say('这个时段无法安排，请换个时间');break}
   if((s.plan.response||index!=null)&&!inWindow(after)){say('超出可安排时段，请换个时间');break}
   if(target?.pin&&!manual){say('固定安排需要手动调整');break}
   backup(s)
   delete s.previousRemember
   if(after.tomorrow){s.tomorrow.push(after);target.deleted=true}
   else if(before)Object.assign(target,after)
   else s.tasks.push(after)
   if(second)s.tomorrow.push(available(s,second))
   if(index!=null)s.backlog.splice(index,1)
   s.asked=true;s.day=17;s.runTo=0;moveTo('applied');break
 }
 case 'listening':
   if(!s.record){goto('error');break}
   Object.assign(s,{fromText:false,transcript:sampleSentence,captureTitle:'读书',captureStart:1200,captureLen:30,second:true});goto('listening');break
 case 'typeTask':{
   const txt=s.typed.trim()
   if(!txt){warn('先写一件想做的事');break}
   if(/推迟|往后推/.test(txt)){goto('clarify');break}
   const m=txt.match(/([01]?\d|2[0-3])[:：]([0-5]\d)/)
   s.captureTitle=txt===sampleSentence||txt==='今晚八点读书半小时'?'读书':m?txt.replace(m[0],'').trim()||'新任务':txt
   s.transcript=txt;s.fromText=true;s.captureStart=m?+m[1]*60+Number(m[2]):1200;s.captureLen=30;s.second=false;goto('review');break
 }
 case 'toInbox':if(!s.typed.trim()){warn('先写一件想做的事');break}
    backup(s);s.backlog.push(s.typed.trim());s.typed='';goto('inbox');break
 case 'saveCapture':saveCapture();break
 case 'changeCapture':s.candidate={title:s.captureTitle,start:s.captureStart,len:s.captureLen};goto('changeCapture');break
 case 'commitCapture':{
   const e=s.candidate
   if(!e.title.trim()||!Number.isFinite(e.start)||!(e.len>=5&&e.len<=360)||e.start+e.len>1440){warn('请检查标题、时间和时长');break}
   s.captureTitle=e.title;s.captureLen=e.len;s.captureStart=e.start;replaceForm('review');break
 }
 case 'identify':{
   const hit=s.tasks.find(a=>a.id===num&&!a.deleted);if(!hit){say('这项任务已移除');break}
   s.id=num;propose(hit,hit.start+30);break
 }
 case 'startFocus':case 'startRest':
   if(op==='startFocus'&&(!t||t.done)){say('请选择未完成的任务');break}
   makeTimer(s,op==='startRest');goto(s.kind);break
 case 'pauseTimer':sync(s);s.runTo=0;goto('paused',true);break
 case 'resumeTimer':
   if(!s.remain){if(s.kind==='rest')goto('home');else goto('finish',true);break}
   s.runTo=Date.now()+s.remain*1000;goto(s.kind,true);break
 case 'stopTimer':s.runTo=0;goto('home');break
 case 'finish':
   if(s.kind==='rest'&&['rest','paused'].includes(s.k)){s.runTo=0;goto('home');break}
   if(s.k==='focus'){sync(s);s.runTo=0;goto('paused',true)}
   s.runTo=0;s.actual=t.len;s.reflection='';goto('finish');break
 case 'adjust':s.actual=Math.min(360,Math.max(5,s.actual+num));break
 case 'complete':{
   backup(s);t.done=true;t.actual=s.actual;s.runTo=0
   if(s.reflection.trim())s.notes.unshift({text:s.reflection,when:'刚刚 · '+t.title})
   moveTo('day');say('已完成 · '+s.actual+' 分钟');break
 }
 case 'memoryNote':if(s.notes[num]){s.memo=num;goto('insight')}else say('这条记录已移除');break
 case 'note':s.draft='';s.editing=false;goto('note');break
 case 'sampleNote':s.draft=memoryExample;break
 case 'rewrite':if(!s.notes[s.memo]){say('这条记录已移除');break}
    s.draft=s.notes[s.memo].text;s.editing=true;goto('note');break
 case 'saveNote':{
   if(!s.draft.trim()){warn('写一句话，或试试语音示例');break}
   backup(s)
   if(s.editing&&s.notes[s.memo])s.notes[s.memo].text=s.draft
   else{s.notes.unshift({text:s.draft,when:'今天 15:30'});s.memo=0}
   s.asked=true;s.editing=false;moveTo('saved');break
 }
 case 'removeNote':backup(s);s.notes.splice(s.memo,1);s.memo=0;moveTo('memory');say('已移除随记');break
 case 'buffer':s.buffer=num;s.remember=true;s.rollback=null;break
 case 'reminder':s.reminder=num;s.notify=true;break
 case 'erase':s.confirm=true;break
 case 'noErase':s.confirm=false;break
 case 'deleteAll':
   s.notes=[];s.rollback=null;s.remember=false;s.buffer=15;s.confirm=false;s.memo=0;s.draft='';s.editing=false
   delete s.previousRemember
   say('已清空随记和排程偏好');break
 case 'saveHours':
    if(!s.openAt||!s.closeAt||s.openAt>=s.closeAt){warn('开始时间要早于结束时间');break}
    s.savedHours=hoursSnapshot(s);replaceForm('settings');say('已更新可安排时段');break
 case 'tag':s.tag=part;break
 default: if(catalog[op])goto(op);else console.warn('Unknown action',raw)
 }
 sync(s)
}
