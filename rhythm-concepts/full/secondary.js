const signature=['home','welcome','day','inbox','detail','listening','review','plan','focus','rest','chat','memory','settings','empty']
function contentFor(s){
 if(signature.includes(s.k))return ({B:viewB,C:viewC,D:viewD})[s.v](s.k,s)
 return auxiliary(s)
}
function results(s){
 const txt=s.query.trim().toLowerCase()
 const all=[...s.tasks.filter(x=>!x.deleted).map(t=>[t.title,range(t),t.icon,'task:'+t.id,'任务']),...s.notes.map((n,i)=>[n.text,n.when,'feather','memoryNote:'+i,'随记'])]
 const list=all.filter(([t,,,,tag])=>t.toLowerCase().includes(txt)&&(s.tag==='全部'||s.tag===tag))
 return list.map(([name,sub,icon,action])=>uxRow(action,icon,esc(name),esc(sub))).join('')||`<div class="x-blank">${I('search',28)}<b>没有找到符合的内容</b><small>换个关键词，或试试其他分类。</small></div>`
}
function uxRow(a,icon,title,desc='',tail=arrow){
 return btn(a,`<i class="x-ico">${I(icon,20)}</i><span><b>${title}</b>${desc?`<small>${desc}</small>`:''}</span>${tail}`,'x-row')
}
function auxiliary(s){
 const {k,v,task:t}=s,B=v==='B',C=v==='C',D=v==='D',variant=(b,c,d)=>B?b:C?c:d
 const tag=(a,x,checked)=>btn(a,x,'x-seg'+(checked?' is-on':''))
 const control=(id,text,checked)=>tag(id,text,checked)
 const primary=(a,x)=>btn(a,x,'x-pri')
 const minor=(a,x)=>btn(a,x,'x-min')
 const icon=(a,x,label)=>ib(a,x,label,'x-icon',21)
 const header=(title,r='')=>`<header class="x-head">${icon('back','chevron-left','返回')}<strong>${title}</strong><div>${r}</div></header>`
 const bar=content=>`<footer class="x-bar">${content}</footer>`
 const page=(name,html,cta='',r='')=>`<section class="x-screen">${header(name,r)}<div class="x-body">${html}</div>${cta?bar(cta):''}</section>`
 const head=(text,desc='',glyph='')=>`<div class="x-hero">${glyph&&D?`<span class="x-pal">${buddy()}</span>`:glyph&&C?`<span class="x-moon">${I(glyph,24)}</span>`:''}<div><h1>${text}</h1>${desc?`<p>${desc}</p>`:''}</div></div>`
 const label=text=>`<h3 class="x-label">${text}</h3>`
 const pack=html=>`<div class="x-pack">${html}</div>`
 const opt=(id,icon,title,sub)=>uxRow('toggle:'+id,icon,title,sub,`<i class="x-switch ${s[id]?'selected':''}" role="switch" aria-label="${title}" aria-checked="${s[id]}"></i>`)
 const options=(name,vals,selected,unit=' 分钟')=>`<div class="x-options">${vals.map(x=>control(name+':'+x,x+unit,x===selected)).join('')}</div>`
 const field=(name,key,value,type='text',attr='')=>`<label class="x-field"><span>${name}</span><input aria-label="${name}" data-field="${key}" type="${type}" value="${esc(value)}" ${attr}></label>`
 const time=(name,key,val)=>field(name,key,typeof val==='number'?clock(val):val,'time')
 const pair=(a,b)=>`<div class="x-pair">${a+b}</div>`
 const text=(name,key,val,ph,rows=3)=>`<label class="x-area">${name}<textarea rows="${rows}" data-field="${key}" aria-label="${name||ph}" placeholder="${ph}" maxlength="160">${esc(val)}</textarea></label>`
 const hint=(symbol,txt)=>`<p class="x-hint">${I(symbol,16)}<span>${txt}</span></p>`
 const done=(a,x)=>primary(a,I('check',19,2.2)+x)
 const summary=(task,when='')=>`<div class="x-summary">${I(task.icon,23)}<span><b>${esc(task.title)}</b><small>${when||range(task)}</small></span>${task.pin?I('lock-keyhole',17):''}</div>`
 const flag=(iconName,title,detail)=>`<div class="x-stamp"><div class="x-badge">${I(iconName,34,1.7)}</div><h1>${title}</h1><p>${detail}</p></div>`
 const mon=(d)=>`12 月 ${d} 日`
 const taskList=d=>d===17?s.tasks.filter(x=>!x.deleted).sort((a,b)=>a.start-b.start):d===18?s.tomorrow:[]
 const timeline=(d,max=3)=>taskList(d).length?taskList(d).slice(0,max).map(x=>btn(x.tomorrow?'day:18':'task:'+x.id,`<time>${clock(x.start)}</time><i class="x-color n${x.id}"></i><b>${esc(x.title)}</b>${x.pin?I('lock-keyhole',14):''}${arrow}`,'x-event')).join(''):`<p class="x-faint">这一天还没有安排。</p>`
 const heroMeter=(n,sub)=>`<div class="x-paused"><div>${C?dial():D?`<span class="x-pal">${buddy()}</span>`:I('pause',35)}<b>${n}</b><small>${sub}</small></div></div>`
 const before=s.plan.before,after=s.plan.after
 switch(k){
  case 'permissions':return page('权限与连接',
    head(variant('按需开启','由你决定','想用哪些功能？'),'这些选项都可以稍后再改。','shield-check')+
    pack(opt('calendar','calendar-days','系统日历','只用忙闲时段来避开冲突')+opt('record','mic','语音输入','点击录音时才使用麦克风')+opt('notify','bell','通知','提醒即将开始的安排'))+
    hint('lock-keyhole','本次体验使用示例数据，不会请求系统权限。')+
    uxRow('privacy','shield-check','隐私与数据','查看记录的保存方式'),
    primary('home','继续'+I('arrow-right'))+minor('skipPerm','暂时跳过'))
  case 'week':{
   const entries=taskList(17)
   const slots=entries.map(x=>`<i class="x-color n${x.id}" style="top:${Math.max(0,(x.start-840)/420*100)}%;height:${Math.max(3,x.len/420*100)}%"></i>`).join('')
   const columns=dow.map((name,i)=>btn('day:'+(14+i),`<small>${name}</small><b>${14+i}</b><span>${i===3?slots:''}</span>`,i===3?'x-weekday active':'x-weekday',`12 月 ${14+i} 日的日程`)).join('')
   return page('周视图',head('12 月 14 – 20 日')+
    `<div class="x-week"><div class="x-hours">${['14','15','16','17','18','19','20'].map(x=>`<time>${x}:00</time>`).join('')}</div>${columns}<div class="x-now"></div></div>`+
    label('今天 · 周四')+pack(timeline(17,3)),primary('day','查看今天')+minor('month','月视图'),icon('search','search','搜索'))
  }
  case 'month':{
    const list=Array.from({length:31},(_,i)=>btn('date:'+(i+1),`${i+1}${taskList(i+1).length?'<i></i>':''}`,'x-date'+(s.monthDay===i+1?' active':'')+(i===16?' today':''),mon(i+1))).join('')
    return page('月视图',head('2026 年 12 月')+
     `<div class="x-month">${dow.map(n=>`<small>${n}</small>`).join('')}<i></i>${list}</div>`+
     label(mon(s.monthDay)+' · '+(taskList(s.monthDay).length?taskList(s.monthDay).length+' 项安排':'暂无安排'))+pack(timeline(s.monthDay,2)),
     primary('day:'+s.monthDay,'查看 '+mon(s.monthDay))+minor('week','周视图'),icon('search','search','搜索'))
  }
  case 'tomorrow':return page('明天',head('12 月 18 日','明天的安排会保留在这里。','calendar-days')+
   pack(s.tomorrow.map(t=>summary(t)).join('')),primary('day','回到今天'))
  case 'search':return page('搜索',`<label class="x-search">${I('search',19)}<input data-field="query" aria-label="输入关键词" placeholder="搜索任务和随记" value="${esc(s.query)}" type="search"></label>
     <div class="x-options">${['全部','任务','随记'].map(x=>tag('tag:'+x,x,s.tag===x)).join('')}</div>
     <div class="x-results">${results(s)}</div>`, '',icon('month','calendar','日历'))
  case 'capture':return page('快速添加',head(variant('说一句，或写下来','有什么想安排？','交给我来记吧'),'可以一次说几件事，确认后再加入日程。','mic')+
    `<div class="x-capture">${btn(s.record?'listening':'error',wave(43),'x-sound','语音示例')}<strong>点按体验语音</strong></div>`+
    text('','typed',s.typed,'例如，20:00 读书半小时',2)+
    btn('clarify','“帮我往后推半小时”'+I('arrow-up-right',15),'x-example')+
    hint('shield-check','本地演示使用示例转写，不采集声音。'),
    primary('typeTask','预览安排')+minor('toInbox','先放入待安排'))
  case 'changeCapture':case 'edit':{
    const editing=k==='edit',p=editing?s.edit:s.candidate,base=editing?'edit.':'candidate.'
    return page(editing?'编辑任务':'修正识别',
      head(editing?'任务信息':'核对这件事',editing?'今天 · 12 月 17 日':'只修改这一项，其他安排不变。','pen-line')+
      field('任务名称',base+'title',p.title,'text','maxlength="32"')+
      pair(time('开始时间',base+'start',p.start),field('时长（分钟）',base+'len',p.len,'number','min="5" max="360" step="5"'))+
      (editing?label('优先级')+`<div class="x-options">${['从容','普通','优先'].map((x,i)=>tag('priority:'+i,x,p.priority===i)).join('')}</div>`+
       pack(uxRow('fix','lock-keyhole','固定此时段','自动排程不会移动它',`<i class="x-switch ${p.pin?'selected':''}"></i>`))+
       text('备注','edit.info',p.info||'','最小的一步是什么？',2):
       label('原话')+`<div class="x-quote">${wave(21)}<p>${esc(s.transcript)}</p></div>`+
       hint('clock-3','下一步可以检查安排的时间。')),
      done(editing?'saveEdit':'commitCapture',editing?'保存更改':'返回确认')+minor('back','取消'),editing?icon('delete','trash-2','删除任务'):'')
  }
  case 'clarify':return page('确认对象',head(variant('要调整哪一项？','是哪件事？','你说的是哪件事？'),'选好后先看新的时间。','message-circle')+
    `<div class="x-quote">${wave(22)}<p>“帮我往后推半小时。”</p></div>`+label('可以调整')+
    pack(s.upcoming.filter(x=>!x.pin).map(x=>uxRow('identify:'+x.id,x.icon,esc(x.title),range(x))).join('')||'<p class="x-faint">暂时没有可移动的安排。</p>')+
    hint('lock-keyhole','不会自动修改固定的日程。'),primary('capture','重新输入')+minor('back','先不改了'))
  case 'error':return page('语音输入',flag('mic-off',s.record?'没听清最后一句':'语音已关闭',s.record?'已经听到的部分还在，可以接着写。':'可以打开语音，也可以继续打字。')+
    text('保留的草稿','typed',s.typed,'把想说的写下来',3)+hint('lock-keyhole','还没有更改日程。'),
    primary(s.record?'listening':'permissions',s.record?'重新说一次':'前往语音设置')+minor('capture','改用键盘'))
  case 'delete':return page('移除任务',flag('trash-2','删除这项任务？','删除后它会从当天的日程中移除。')+summary(t)+hint('history','确定删除后，仍可在回执中撤销。'),
    btn('doDelete','确认删除','x-pri x-danger')+minor('back','保留任务'))
  case 'conflict':{
   const {attempt,block}=s
   return page('时间冲突',head(variant('这个时段已有安排','留住原来的安排','时间撞上啦'),'优先保留已有日程，换到下一个空档。','clock-3')+
    `<div class="x-collision"><div><small>想要安排</small><b>${esc(attempt.title)}</b><time>${range(attempt)}</time></div><div><small>${I(block.pin?'lock-keyhole':'calendar-days',13)} 已有安排</small><b>${esc(block.title)}</b><time>${range(block)}</time></div></div>`+
    label('建议改到')+summary(after)+hint('clock-3',`留出 5 分钟过渡，仍然保留 ${after.len} 分钟。`),
    primary('applyPlan','采用 '+clock(after.start)+' 的安排')+minor('custom','自己选时间'))
  }
  case 'tomorrowPreview':case 'applied':{
    const applied=k==='applied'
    return page(applied?'已更新':'确认改期',
     flag(applied?'check':'calendar-days',applied?'安排好了':'改到明天吗？',applied?'可以回到日程，也可以撤销这次修改。':'只移动这一项，不改变任务时长。')+
     `<div class="x-receipt"><strong>${esc(after.title)}</strong>${before?`<del>${range(before)}</del>`:''}<b>${after.tomorrow?'明天 ':''}${range(after)}</b></div>`+
     hint('lock-keyhole','其他安排保持原来的时间。'),primary(applied?(after.tomorrow?'day:18':'day'):'applyPlan',applied?'查看日程':'确认调整')+minor(applied?'undo':'back',applied?'撤销调整':'保留原安排'))
  }
  case 'snooze':return page('稍后再做',head('留出一点时间','选择新的开始时间，确认前不会生效。','coffee')+
    summary(t)+`<div class="x-delays">${[15,30,60,120].map(m=>btn('laterBy:'+m,`<b>${m<60?m+' 分钟':m/60+' 小时'}后</b><small>${clock(t.start+m)} 开始</small>`)).join('')}</div>`+
    pack(uxRow('laterBy:tonight','moon','今晚',clock(Math.max(t.start+15,1140)))+uxRow('laterBy:tomorrow','sun','明天上午','09:00')),
    primary('custom',I('clock-3')+'自己选时间'))
  case 'custom':return page('自定义时间',head('换个时段','今天 · 12 月 17 日','calendar-clock')+
    summary(s.history.at(-1)==='conflict'?s.plan.after:t)+
    pair(time('开始','start',s.start),time('结束','end',s.end))+
    label('今天其他安排')+pack(s.tasks.filter(x=>!x.deleted&&x.id!==t.id&&!x.done).map(x=>summary(x)).join(''))+
    hint('shield-check','如果新时间有冲突，会先提供其他空档。'),primary('customApply','预览调整')+minor('back','取消'))
  case 'paused':return page('已暂停',heroMeter(s.timerText,s.kind==='rest'?'剩余休息时间':'剩余专注时间')+
    `<div class="x-middle"><h2>${s.kind==='rest'?'先停一下':esc(t.title)}</h2><p>准备好了，再从这里继续。</p></div>`,
    primary('resumeTimer',I('play',18)+'继续'+(s.kind==='rest'?'休息':'专注'))+minor(s.kind==='rest'?'stopTimer':'snooze',s.kind==='rest'?'结束休息':'换个时间'),icon('stopTimer','x','结束计时'))
  case 'finish':return page('完成确认',head(variant('这件事做完了','收个尾吧','辛苦啦！'),'花了多久？可以改成实际用时。','check')+
    summary(t)+`<div class="x-step">${icon('adjust:-5','minus','减少五分钟')}<strong>${s.actual}<small> 分钟</small></strong>${icon('adjust:5','plus','增加五分钟')}</div>`+
    text('留句话给自己（选填）','reflection',s.reflection,'有什么下次还想用的方法？',3)+hint('book-open','写下的心得会保存在随记里。'),
    done('complete','确认完成')+minor('back','返回任务'))
  case 'note':return page('记一刻',head(variant('留下一个细节','别让这个瞬间溜走','我在听，慢慢说'),'一句话就好，随时可以回来改。','feather')+
    (s.editing?hint('feather',esc(s.notes[s.memo]?.when||'随记')):s.tasks[0].deleted?'':summary(s.tasks[0],'今天 · '+range(s.tasks[0])))+text('','draft',s.draft,'面试里，哪句话让你印象最深？',5)+
    btn('sampleNote',wave(20)+'使用语音示例','x-example')+hint('lock-keyhole','只会保留你确认保存的内容。'),primary('saveNote','保存到随记')+minor('back',s.editing?'取消修改':'先不记了'),s.editing?icon('removeNote','trash-2','删除这条随记'):'')
  case 'saved':return page('已保存',flag('book-open','这段话留下来了','之后可以在「我的记忆」中查看。')+
    `<div class="x-quote">${I('feather')}<p>${esc(s.notes[s.memo]?.text||'')}</p></div>`+
    uxRow('rewrite','pen-line','修改这条随记')+uxRow('insight','clock-3','看看这次排程的依据'),primary('memory','打开我的记忆')+minor('home','回到今天'))
  case 'insight':return page('排程偏好',head(variant('面试后留出空档','给自己一点缓冲','留点时间喘口气'),'由你决定是否用于之后的建议。','history')+
    pack(opt('remember','clock-3','面试后留出时间','仅影响灵活任务'))+
    options('buffer',[15,30,45],s.remember?s.buffer:0)+label('偏好来源')+
    `<div class="x-quote">${I('message-circle',20)}<p>来自你上次在面试后选择的休息时间。不会从随记中自动推断。</p></div>`+
    (s.notes[s.memo]?label('回看随记')+pack(uxRow('rewrite','feather',esc(s.notes[s.memo].text),esc(s.notes[s.memo].when),I('pen-line',18))):''),
    primary('plan','预览今天的安排')+minor('memory','返回记忆'))
  case 'privacy':return page('隐私与数据',head('由你决定留下什么','所有示例只保留在当前页面中，刷新即可清空。','shield-check')+
    pack(uxRow('permissions','smartphone','设备访问权限','语音、通知和日历')+opt('remember','history','允许使用排程偏好','仅使用你主动选择的时间')+uxRow('memory','book-open','随记与记忆',`${s.notes.length} 条记录`))+
    hint('lock-keyhole','原型不上传文字、音频或日程。')+
    (s.confirm?`<div class="x-confirm"><b>清空 ${s.notes.length} 条随记和排程偏好？</b><p>日程仍会保留，这次操作无法撤销。</p>${pair(minor('noErase','保留'),btn('deleteAll','确定清空','x-pri x-danger'))}</div>`:btn('erase',I('trash-2',17)+'清空个人记录','x-red')),primary('back','完成'))
  case 'reminders':return page('提醒与免打扰',head('按自己的节奏来','任务提醒和主动问候可以分开管理。','bell')+
     pack(opt('notify','bell','任务提醒','按日程开始时间提前通知'))+
     options('reminder',[5,10,15],s.notify?s.reminder:0)+
     pack(opt('checkIn','message-circle','结束后问一句','只在合适的时候问候')+opt('quiet','bell-off','今天先别问我','暂停本日主动对话'))+
     label('每天的安静时段')+pair(time('从','muteAt',s.muteAt),time('到','wakeAt',s.wakeAt)),done('settings','完成'))
  case 'hours':return page('可安排时段',head('给日程划个范围','自动找时间时，只使用你允许的时段。','sun')+
    `<div class="x-band">${I('sunrise',26)}<strong>${s.openAt} – ${s.closeAt}</strong>${I('sunset',26)}</div>`+
    pair(time('最早开始','openAt',s.openAt),time('最晚结束','closeAt',s.closeAt))+
    pack(opt('protectedLunch','coffee','保留午休','12:00 – 13:00')+opt('smart','calendar-clock','安排灵活任务','确认后才更新日历'))+
    hint('lock-keyhole','已固定的日程不会因为这些设置而移动。'),done('saveHours','保存时段'))
 }
 return ''
}
