function viewC(k,s) {
  const icon=(key,n=20)=>I(key,n,1.7)
  const tag=(key,caption)=>`<span class="c-tag">${icon(key,16)}${caption}</span>`
  const primary=(a,label,i='')=>btn(a,(i?icon(i,20):'')+label,'c-primary')
  const ghost=(a,label,i='')=>btn(a,(i?icon(i,18):'')+label,'c-ghost')
  const small=(a,i,label)=>ib(a,i,label,'c-icon',20,1.7)
  const end=(html)=>`<footer class="c-actions">${html}</footer>`
  const head=(name,right='',left=small('back','chevron-left','返回'))=>
    `<header class="c-head">${left}<h2>${name}</h2>${right||'<i></i>'}</header>`
  const word=`<span class="c-brand">${logo(26)}Rhythm</span>`
  const label=(value)=>`<small class="c-label">${value}</small>`
  const row=(a,key,text,detail='',after=icon('chevron-right',17))=>
    btn(a,`<span class="c-rowicon">${icon(key,19)}</span><span><b>${esc(text)}</b>${detail?`<small>${esc(detail)}</small>`:''}</span>${after}`,'c-row')
  const toggle=(on)=>`<span class="c-switch ${on?'on':''}" aria-label="${on?'已开启':'已关闭'}"><i></i></span>`
  const chevron=icon('chevron-right',17)
  const next=s.next
  const slot=(t)=>btn(`task:${t.id}`,`<span class="c-next-icon">${icon(t.icon,21)}</span>
     <span><small>下一项　${clock(t.start)}</small><b>${esc(t.title)}</b></span>${chevron}`,'c-next')
  const nextBar=()=>`<footer class="c-nextbar">${next?slot(next):btn('day','回看今天'+chevron,'c-next')}
    ${btn('capture',wave(24),'c-rec','用语音或文字添加')}</footer>`
  const ring=(type,main,subtitle,glyph,live=false)=>`<div class="c-face c-${type}">
    <div class="c-contour">${dial()}</div>
    <div class="c-center">${icon(glyph,24)}<strong${live?' data-timer':''}>${main}</strong><span>${subtitle}</span></div></div>`
  // Fine, overlapping contours give each full-screen transition its own shape.
  function tide(style='arch'){
    const type=style==='voice'?1:style==='flat'?2:0
    const lines=[]
    for(let l=0;l<41;l++){
      const f=l/40,phase=(f-.5)*Math.PI
      const ink=f<.37?'#5b9dff':f<.53?'#55d6ff':f<.82?'#66f9e2':'#b6ffd0'
      let path=''
      for(let x=0;x<=390;x+=5){
        const a=x/390
        const env=Math.sin(Math.PI*a)
        const y=type===1?83+(12+47*env**4)*Math.sin(a*16+phase*1.24)*Math.cos(5*a-phase*.47)+Math.sin(12*a+f*6)*10:
          type===2?80+Math.sin(a*5+phase)*env*22+Math.sin(3*a+phase*.5)*20+f*26:
            84+Math.sin(6*a+phase*.61)*32+Math.cos(a*7+phase*.4)*19+Math.sin(9*a+phase*1.5)*13+19*Math.cos(3*a-phase)
        path+=(x===0?'M':'L')+x+','+y.toFixed(1)
      }
      lines.push(`<path stroke="${ink}" opacity="${l%6===0?'.82':'.48'}" d="${path}"/>`)
    }
    return `<svg aria-hidden="true" class="c-tide c-${style}" viewBox="0 0 390 170" fill="none" stroke-width=".64">${lines.join('')}</svg>`
  }
  function orbit(glyph='wind'){
    return `<div class="c-orbit" aria-hidden="true"><span></span><span></span><span></span>${icon(glyph,36)}</div>`
  }
  function timeline(t){
    const title=esc(t.title)
    return btn('task:'+t.id,`<span class="c-clock">${clock(t.start)}</span><span class="c-stem"><i></i></span>
     <span class="c-item"><b>${title}</b><small>${t.len} 分钟${t.pin?'　'+icon('lock-keyhole',12)+' 固定':''}</small></span>${t.done?icon('circle-check',19):chevron}`,
       'c-event '+(t.done?'c-done':next?.id===t.id?'c-first':''))
  }
  const question=!s.asked&&!s.quiet&&s.checkIn!==false&&!s.runTo
  switch(k){
    case 'home': {
      const gap=Math.max(0,(next?.start??930)-930)
      const title=question?'面试结束了，歇一会儿吧。':next?'接下来，按自己的节奏。':'今天的事，都告一段落了。'
      return `<div class="c-home">
        <header class="c-top">${btn('memory',word,'c-word','Rhythm 记忆')}${btn('day','今日'+icon('list',19),'c-menu')}</header>
        <section class="c-stage">
          <p>${title}</p>
          ${ring('waiting',String(gap).padStart(2,'0')+':00',next?'距离下一项':'今日已清空','wind')}
          <div class="c-pair">${primary('startRest','休息 5 分钟','play')}${small(next&&!next.pin?'plan':'settings','sliders-horizontal',next&&!next.pin?'调整日程':'偏好设置')}</div>
          ${question?ghost('chat','说说刚才的面试','mic'):ghost('note','记下这一刻','feather')}
        </section>${nextBar()}</div>`
    }
    case 'welcome':
      return `<div class="c-welcome">
        <div class="c-welcome-head">${word}${small('back','x','关闭')}</div>
        <div class="c-sky">${tide()}</div>
        <div class="c-manifesto"><h1>给今天，<br>留一点空白。</h1>
          <p>说出接下来想做的事。<br>我来找合适的时间，也留出休息的间隙。</p></div>
        ${end(btn('privacy',icon('shield-check',17)+' 记录由你掌握，了解隐私设置 '+chevron,'c-privacy')+primary('permissions','开始使用','arrow-right'))}
      </div>`
    case 'day':{
      const list=s.tasks.filter(t=>!t.deleted).sort((a,b)=>a.start-b.start)
      const past=list.filter(t=>t.start<930),future=list.filter(t=>t.start>=930)
      return `${head('今日安排',small('settings','settings-2','打开设置'))}
        <div class="c-calhead">${btn('month','12 月 '+icon('chevron-down',17),'c-month')}${btn('week','本周'+icon('calendar-range',17),'c-weeklink')}${small('search','search','搜索日程和随记')}</div>
        <div class="c-dates">${'一二三四五六日'.split('').map((d,i)=>btn('day:'+(i+14),`<small>${d}</small><b>${i+14}</b>`,s.day===i+14?'c-selected':'')).join('')}</div>
        <div class="c-scroll">
          ${past.map(timeline).join('')}
          <div class="c-now"><b>15:30</b><i></i>${question?btn('chat','聊聊面试'+icon('arrow-up-right',14),'c-ask'):''}</div>
          ${future.map(timeline).join('')||ghost('capture','添加一件事','plus')}
        </div>
        <nav class="c-bottom">${ghost('inbox','待安排'+(s.backlog.length?' '+s.backlog.length:''),'inbox')}${btn('capture',wave(25),'c-capture','添加日程')}${ghost('memory','记忆','book-open')}</nav>`
    }
    case 'inbox':
      return `${head('待安排',small('capture','plus','添加任务'))}
        <div class="c-inboxhero"><div>${tag('inbox','稍后再做')}<h1>${s.backlog.length?'哪件事适合今天？':'都安排好了。'}</h1><p>${s.backlog.length?'选一件事，先看看可以放在哪个空档。':'有了新想法，随时说给我听。'}</p></div>${tide('flat')}</div>
        <div class="c-list">${s.backlog.map((x,i)=>row('pick:'+i,'circle',x,'',icon('calendar-clock',21))).join('')}</div>
        ${end(ghost('day','查看今天的安排','calendar-days')+primary('capture','再记一件事','plus'))}`
    case 'detail':{
      const t=s.task
      return `${head('日程详情',small('edit','pencil-line','编辑日程'))}
        <div class="c-detail">
          <div class="c-eventtitle">${tag(t.icon,t.done?'已完成':t.pin?'固定日程':'灵活安排')}<h1>${esc(t.title)}</h1></div>
          <div class="c-timeblock"><strong>${range(t)}</strong><span>今天　·　${t.len} 分钟</span>
           <div class="c-ruler">${Array.from({length:53},()=>'<i></i>').join('')}</div>
          </div>
          ${t.info?`<div class="c-hint">${icon(t.pin?'map-pin':'notebook-text',18)}<p>${esc(t.info)}</p></div>`:''}
          <div class="c-list">${t.done?row('note','feather','留一句随记'):!t.pin?row('snooze','clock-3','晚点开始'):row('edit','lock-keyhole','固定时间','自动排程不会移动这项日程')}
            ${row('delete','trash-2','删除日程')}</div>
        </div>
        ${end(t.done?ghost('reopen','标为未完成','undo-2')+primary('day','回到今天'):ghost('finish','标为完成','check')+primary('startFocus','开始专注','play'))}`
    }
    case 'listening':{
      const demo='今晚八点读书半小时，明早提醒我回邮件。'
      const text=s.transcript||demo
      return `<div class="c-listen">${head('语音记录',small('capture','keyboard','改用键盘'),small('back','x','取消语音'))}
        <div class="c-readout"><span class="c-recstatus"><i></i> 正在听 · 语音示例</span>
        <p>${text===demo?'今晚八点读书半小时，<br>明早提醒我回邮件。':esc(text)}</p></div>
        <div class="c-sound">${tide('voice')}</div>
        ${end(btn('review','<i></i>','c-stop','结束语音并预览')+'<p>轻触结束，预览安排</p>')}</div>`
    }
    case 'review':{
      const two=!s.fromText&&s.second
      const first=clock(s.captureStart)+' – '+clock(s.captureStart+s.captureLen)
      return `${head('确认日程',small('capture','mic','重新输入'))}
        <div class="c-reviewhead">${label(s.fromText?'文字记录':'语音转写')}<p>${esc(s.transcript||s.captureTitle)}</p></div>
        <div class="c-reviewlist"><h2>可以这样安排</h2>
         ${btn('changeCapture',`<span class="c-rowicon">${icon('book-open')}</span><span><small>今天　${first}</small><b>${esc(s.captureTitle)}</b></span>${icon('pencil-line',18)}`,'c-row')}
         ${s.fromText?'':btn('toggle:second',`<span class="c-rowicon">${icon('send')}</span><span><small>明天　09:00 – 09:15</small><b>给小林回邮件</b></span>${icon(two?'circle-check':'circle',23)}`,'c-row '+(two?'c-include':'c-exclude'),two?'取消添加回邮件':'同时添加回邮件')}
        </div>
        ${end(ghost('changeCapture','修改时间','clock-3')+primary('saveCapture',two?'添加两项日程':'添加到日程','check'))}`
    }
    case 'plan':{
      const {before,after}=s.plan, fixed=s.tasks.find(t=>t.pin&&!t.done&&!t.deleted)
      const later=before&&after.start>before.start
      return `${head('排程预览')}
        <div class="c-plan">
          <h1>${later?'多歇一会儿。':before?'换一个时间。':'找到了一个空档。'}</h1>
          <p>${later?`把「${esc(after.title)}」往后移 ${after.start-before.start} 分钟。`:`「${esc(after.title)}」需要 ${after.len} 分钟。`}</p>
          <div class="c-move">${before?`<del>${range(before)}</del>${icon('arrow-down',19)}`:label('今天')}<strong>${range(after)}</strong>
           ${fixed?`<div>${icon('lock-keyhole',14)} ${clock(fixed.start)} ${esc(fixed.title)}保持不变</div>`:''}
          </div>
          ${row('conflict','clock-3','看看别的时间')}
          ${before&&before.id===1&&!s.plan.manual?row('toggle:remember','history','记住这个偏好',`下次面试后也多留 ${s.buffer} 分钟`,toggle(s.remember)):''}
        </div>
        ${end(primary('applyPlan',before?'确认调整':'加入今天的日程')+ghost('back',before?'保留原安排':'暂不安排'))}`
    }
    case 'focus':
      return `<div class="c-focusing">${head('专注中',null,small('back','chevron-down','返回'))}
        <div class="c-session"><h1>${esc(s.task.title)}</h1>
          ${ring('focused',s.timerText,'剩余时间','timer',true)}
          <p>这段时间，我会保持安静。</p>
        </div>
        ${end(`<div class="c-pair">${primary('pauseTimer','暂停','pause')}${btn('finish',icon('check',21)+' 完成','c-finish')}</div>`)}</div>`
    case 'rest':
      return `<div class="c-resting">${head('休息中',null,small('back','chevron-down','返回'))}
        <div class="c-session"><div class="c-restclock">${orbit()}<strong data-timer>${s.timerText}</strong></div>
          <h1>慢慢呼吸。</h1><p>放松肩膀，让眼睛离开屏幕。</p>
        </div>
        ${end(`<div class="c-pair">${primary('pauseTimer','暂停','pause')}${btn('stopTimer',icon('square',17)+' 结束','c-finish')}</div>`)}</div>`
    case 'chat':
      return `<div class="c-chat">${head('聊一会儿',small('settings','sliders-horizontal','对话偏好'))}
        <section class="c-chatbody"><div class="c-sound">${tide('voice')}</div>
        <div class="c-message">${label('15:30　产品经理面试结束')}<h1>刚才的面试，<br>聊得怎么样？</h1></div>
        <div class="c-replies">${btn('note',icon('smile',18)+' 挺顺利的')}${btn('tired',icon('coffee',18)+' 有点累了')}</div></section>
        ${end(primary('note','说说刚才的感受','mic')+ghost('later','晚点再聊'))}</div>`
    case 'memory':
      return `${head('我的记忆',small('settings','settings-2','打开设置'))}
        ${btn('insight',`<div>${tag('history','排程偏好')}<h2>${s.remember?'面试结束后，<br>给自己多留 '+s.buffer+' 分钟。':'暂不使用偏好。<br>安排由你决定。'}</h2></div>${icon('arrow-up-right',21)}${tide('flat')}`,'c-insight')}
        <div class="c-journalhead"><h2>最近的随记</h2>${small('privacy','lock-keyhole','隐私和记忆管理')}</div>
        <div class="c-journal">${s.notes.length?s.notes.map((n,i)=>btn('memoryNote:'+i,`<div>${esc(n.when)}${icon('chevron-right',15)}</div><p>${esc(n.text)}</p>`)).join(''):'<p>写下第一条随记吧。</p>'}</div>
        ${end(primary('note','写一条随记','feather'))}`
    case 'settings':
      return `${head('设置')}
        <div class="c-settings">
          <div class="c-identity">${word}${tide('flat')}</div>
          ${label('日常节奏')}${row('hours','clock-3','可安排时段')}${row('reminders','bell','提醒与主动问候')}${row('toggle:quiet','moon','今天先别问我','暂停主动问候，保留日程提醒',toggle(s.quiet))}
          ${label('隐私与记录')}${row('memory','book-open','我的记忆')}${row('permissions','sliders-horizontal','设备权限')}${row('privacy','shield-check','隐私与数据')}
          ${row('welcome','sparkles','重新看介绍')}
        </div>`
    case 'empty':
      return `<div class="c-empty">${head('12 月 '+s.day+' 日',small('month','calendar-days','查看月历'))}
        <div class="c-session">${orbit('sun')}<h1>这一天，还很空。</h1><p>有了想做的事，说一句就好。</p></div>
        ${end(primary('capture','说一句','mic')+ghost('day:17','回到今天'))}</div>`
    default:return ''
  }
}
