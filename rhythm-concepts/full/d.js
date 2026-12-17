// 搭子 · A conversation, a ticket for the next task, and a private notebook.
function viewD(k,s) {
  const next = s.next
  const arrow = I('chevron-right',17,2)
  const word = 'Rhythm<span>.</span>'
  const back = ib('back','chevron-left','返回','d-round',23,2)
  const head = (name,extra='')=>`<header class="d-head">${back}<h2>${name}</h2><div>${extra}</div></header>`
  const main = (act,txt,icon='')=>btn(act,(icon?I(icon,21,2):'')+txt,'d-main')
  const link = (act,txt)=>btn(act,txt,'d-link')
  const chip = (act,txt,icon='')=>btn(act,(icon?I(icon,18,2):'')+txt,'d-chip')
  const toggle = on=>`<span class="d-switch ${on?'d-on':''}"><i></i></span>`
  const speak = (a='listening',text='和我说说',keyboard='capture')=>`<div class="d-input">${btn(a,wave(24)+text,'d-speak')}${ib(keyboard,'keyboard','用键盘输入','d-round d-type',22)}</div>`
  const switchRow = (act,title,caption,on)=>btn(act,`<span class="d-col"><b>${title}</b><small>${caption}</small></span>${toggle(on)}`,'d-switchrow',title+(on?'，已开启':'，已关闭'))
  function pal(mood='') {
    const accessories = {
      headphones:`<g transform="rotate(-10 92 67)" stroke="#211c30" fill="#6552ad" stroke-width="4"><path d="M23 71C20 -10 157 -11 154 71" stroke-width="9" fill="none"/><path d="M25 53Q16 53 16 69T25 85H35V53Z M151 53Q161 53 161 69T151 85H141V53Z"/><rect fill="#211c30" x="28" y="50" height="40" width="10" rx="5"/><rect fill="#211c30" x="139" y="50" height="40" width="10" rx="5"/></g>`,
      sleepy:`<g transform="rotate(-12 97 65)"><path d="M68 62q13 14 26 0m11 0q13 14 26 0" fill="none" stroke="#171423" stroke-width="4" stroke-linecap="round"/></g>`
    }
    return `<span aria-hidden="true" class="d-buddy d-${mood||'happy'}">${buddy()}${mood?`<svg class="d-prop" viewBox="0 0 192 168" fill="none">${accessories[mood]}</svg>`:''}</span>`
  }
  const tiny = (text,mood='')=>`<div class="d-hint">${pal(mood)}<span>${text}</span></div>`
  function ticket(t,label='接下来'){
    return btn(t?'task:'+t.id:'day',`<span class="d-time"><small>${label}</small><b>${t?clock(t.start):'完成'}</b></span><i></i><span class="d-col"><b>${t?esc(t.title):'今天都完成了'}</b><small>${t?t.len+' 分钟':'回看日程'}</small></span>${arrow}`,'d-ticket')
  }
  const tile=(ico,txt,act,value='')=>btn(act,`${I(ico,20,1.9)}<b>${txt}</b>${value?`<small>${value}</small>`:''}${arrow}`,'d-tile')
  const largeIcon=(name,extra='')=>`<div class="d-stamp ${extra}">${I(name,33,2)}</div>`
  const interview = !s.tasks[0].deleted && s.tasks[0].done
  const ask = interview && s.checkIn && !s.quiet && !s.asked
  const buffer = s.remember ? s.buffer : 15
  switch(k){
    case 'home':
      return `<header class="d-top">${btn('memory',word,'d-word','Rhythm 记忆')}${s.integrated?ib('inbox','inbox','待安排','d-round'):''}${ib('settings',s.quiet?'bell-off':'settings-2','偏好设置','d-round')}${ib('day','calendar-days','查看日程','d-round')}</header>
      <div class="d-talk">
        <div class="d-dialog">${ask?'面试结束啦！<br>聊得怎么样？':'好呀，<br>想聊的时候叫我。'}</div>
        ${btn(interview?'chat':'note',pal(s.quiet?'sleepy':''),'d-pal','和搭子聊聊')}
        <div class="d-answers">${ask?
          chip('chat','超顺利','smile')+chip('tired','有点累','coffee')+btn('later','晚点聊','d-later'):
          chip('note','说点什么','message-circle')+chip('memory','翻翻记忆','book-open')}</div>
      </div>
      <div class="d-footer">${ticket(next)}${speak()}</div>`
    case 'welcome':
      return `<header class="d-head">${back}<div></div></header>
        <div class="d-welcome">
          <h1>${word}</h1>
          <div class="d-w-art">${pal()}<span>${I('mic',31,2)}</span><span>${I('heart',30,2)}</span><span>${I('calendar-days',34,2)}</span></div>
          <h2>嗨，我是你的日程搭子。</h2>
          <p>说一句，我帮你安排。<br>想换个节奏，也可以随时告诉我。</p>
        </div>
        <div class="d-footer d-center">${btn('privacy',I('lock-keyhole',15)+'只记住你同意留下的事'+arrow,'d-trust')}${main('permissions','一起开始吧　'+I('arrow-right',20,2))}</div>`
    case 'day': {
      const jobs=s.tasks.filter(t=>!t.deleted).sort((a,b)=>a.start-b.start)
      return `${head('我的日程',ib('search','search','查找日程','d-round'))}
        <div class="d-month">${btn('month','12 月'+I('chevron-down',22,2),'d-mon')}${chip('week','本周','calendar-range')}</div>
        <div class="d-strip">${Array.from('一二三四五六日',(w,i)=>btn('day:'+(i+14),`<small>${w}</small><b>${i+14}</b>`,i+14===s.day?'d-today':'')).join('')}</div>
        <div class="d-agenda">
          ${jobs.map(t=>`<div class="d-event ${t.done?'d-done':''}"><time>${clock(t.start)}</time>
           ${btn('task:'+t.id,`<span class="d-badge d-job${t.id}">${I(t.done?'check':t.icon,22,2)}</span><span class="d-col"><b>${esc(t.title)}</b><small>${t.done?'已完成 · ':''}${t.len} 分钟</small></span>${t.pin?I('lock-keyhole',15):arrow}`,'d-eventbtn')}</div>
           ${t.id===0&&ask?btn('chat',pal()+'刚才的面试怎么样？'+arrow,'d-after'):''}`).join('')||link('capture','记一件事')}
        </div>
        <div class="d-footpair">${btn('inbox',`${I('inbox')} 待安排 · ${s.backlog.length}`,'d-alt')}${main('capture','记一件事','plus')}</div>`
    }
    case 'inbox':
      return `${head('待安排',(s.integrated?ib('search','search','搜索任务与随记','d-round'):'')+ib('capture','plus','添加任务','d-round'))}
        <div class="d-loose">
          <div class="d-postmark">${pal()}<div class="d-dialog">${s.backlog.length?'先放这儿，<br>有空再安排。':'都安排好啦！'}</div></div>
          <div class="d-stack">${s.backlog.map((text,i)=>btn('pick:'+i,`<span class="d-paperclip"></span><span class="d-col"><b>${esc(text)}</b><small>${text.includes('邮件')?'15':'10'} 分钟</small></span><span>找个空档 ${I('arrow-up-right',17,2)}</span>`,'d-slip')).join('')||'<p>暂时没有待安排的事</p>'}</div>
        </div>
        <div class="d-footer">${main('day','看看今天的日程','calendar-days')}</div>`
    case 'detail': {
      const t=s.task
      return `${head('日程详情',ib('edit','pencil-line','编辑这件事','d-round'))}
        <div class="d-detail">
          <div class="d-pass">
            ${largeIcon(t.icon)}<small>${t.done?'已完成':t.pin?'时间固定':'可灵活调整'}</small>
            <h1>${esc(t.title)}</h1>
            <div class="d-stitch"></div>
            <div class="d-timeblock"><span>今天，12 月 17 日</span><strong>${range(t)}</strong><small>${I('clock-3',16)} 共 ${t.len} 分钟</small></div>
            ${t.info?`<div class="d-info">${I(t.pin?'map-pin':'pen-line',18)}${esc(t.info)}</div>`:''}
          </div>
          ${t.id===1&&!t.pin&&s.remember&&interview&&!t.done?btn('insight',I('sparkles',15)+'面试后多留 '+buffer+' 分钟休息'+arrow,'d-trust'):''}
        </div>
        <div class="d-footer">${t.done?main(t.id===0?'chat':'note','聊聊刚才','message-circle')+link('reopen','标为未完成'):main('startFocus','开始专注','play')+(t.pin?link('day','查看全天安排'):link('snooze','晚点再做'))}</div>`
    }
    case 'listening':{
      const bars=Array.from({length:45},(_,j)=>`<i style="height:${Math.round(7+Math.abs(Math.cos(j*.4)*Math.sin(j*.097+1.1))*46+10*Math.abs(Math.sin(j)))}px"></i>`).join('')
      return `${head('语音记录',ib('capture','keyboard','切换键盘','d-round'))}
        <div class="d-listen">
          ${pal('headphones')}
          <div class="d-audio-label"><i></i> 正在听 · 示例</div>
          <p>${esc(s.transcript||'今晚八点读书半小时，明早提醒我回邮件。')}</p>
          <div class="d-bars" aria-hidden="true">${bars}</div>
        </div>
        <div class="d-listenbuttons">${link('back','取消')}${btn('review',I('square',22,2),'d-stop','结束语音并预览')}${link('review','说好了')}</div>`
    }
    case 'review':{
      const multi=!s.fromText && s.second
      return `${head('确认日程')}
        <div class="d-review">
          <div class="d-my">${esc(s.transcript||'今晚八点读书半小时，明早提醒我回邮件。')}</div>
          ${tiny(multi?'这两件事，安排在这里好吗？':'这样安排可以吗？')}
          <div class="d-review-list">
            ${btn('changeCapture',`<span class="d-badge">${I('book-open',22)}</span><span class="d-col"><small>今天　${clock(s.captureStart)} – ${clock(s.captureStart+s.captureLen)}</small><b>${esc(s.captureTitle)}</b></span>${I('pencil-line',19)}`,'d-r-item')}
            ${s.fromText?'':btn('toggle:second',`<span class="d-badge d-gold">${I('bell',22)}</span><span class="d-col"><small>明天　09:00 – 09:15</small><b>给小林回邮件</b></span>${toggle(s.second)}`,'d-r-item '+(multi?'':'d-omit'))}
          </div>
        </div>
        <div class="d-footer">${main('saveCapture',`确认添加 ${multi?2:1} 项`,'check')}${link('capture','重新输入')}</div>`
    }
    case 'plan':{
      const {before,after}=s.plan
      const fixed=s.tasks.find(t=>t.id===2&&t.pin&&!t.done&&!t.deleted)
      return `${head('安排预览')}
        <div class="d-plan">
          ${tiny(before?(s.plan.response&&s.remember?'多歇 '+buffer+' 分钟再开始吧？':'换到这个时间，怎么样？'):'这里刚好有空！')}
          <div class="d-shift">
            <h2>${I(after.icon||'calendar',22)} ${esc(after.title)}</h2>
            ${before?`<div class="d-before"><small>原来</small><del>${range(before)}</del></div>`:''}
            <div class="d-new"><small>现在</small><b>${range(after)}</b></div>
          </div>
          ${fixed&&after.id!==fixed.id?btn('conflict',`${I('lock-keyhole',17)}<span>${clock(fixed.start)} ${esc(fixed.title)}保持不变</span>${arrow}`,'d-fixed'):link('conflict','看看其他安排')}
          ${before&&(before.id===1||s.plan.response)?switchRow('toggle:remember','记住我的偏好','面试后多留 '+buffer+' 分钟休息',s.remember):''}
        </div>
        <div class="d-footer">${main('applyPlan',before?'就这样调整':'加入今天的日程','check')}${link('back',before?'保留原安排':'再想想')}</div>`
    }
    case 'focus':
    case 'rest':{
      const rest=k==='rest'
      return `${head(rest?'休息一下':'专注中')}
        <div class="d-timer ${rest?'d-break':''}">
          <div class="d-turntable">
            <div class="d-ticks"></div>
            ${pal(rest?'sleepy':'headphones')}
            ${rest?'<span class="d-zzz">z <b>z</b> <strong>Z</strong></span>':''}
            <strong data-timer>${s.timerText}</strong>
          </div>
          <h2>${rest?'放松肩膀，慢慢呼吸。':esc(s.task.title)}</h2>
          <p>${rest?next?'接下来 · '+clock(next.start)+' '+esc(next.title):'到时间我会轻轻提醒你。':`这 ${Math.min(25,s.task.len)} 分钟，专心做一件事。`}</p>
        </div>
        <div class="d-footer">${rest?main('pauseTimer','暂停一下','pause')+link('stopTimer','结束休息'):main('pauseTimer','暂停一下','pause')+link('finish','我做完了')}</div>`
    }
    case 'chat':
      return `${head('和搭子聊聊',ib('memory','book-open','翻翻记忆','d-round'))}
        <div class="d-chat">
          ${btn('task:0',`${I('video',17)} 产品经理面试　·　15:30 结束 ${arrow}`,'d-convo-event')}
          ${tiny('面试结束啦！聊得怎么样？')}
          <div class="d-my">比想象中顺利！</div>
          ${tiny('太好了！哪一刻让你觉得，<br>“嗯，这题我答得真不错”？')}
          <div class="d-answers">${chip('note','记下这一刻','pen-line')}${chip('tired','有点累','coffee')}</div>
        </div>
        <div class="d-footer"><div class="d-chatsub">${link('later','晚点聊')}${link('startRest','休息 5 分钟')}</div>${speak('note','接着说','note')}</div>`
    case 'memory':
      return `${head('我的记忆',ib('settings','settings-2','偏好设置','d-round'))}
        <div class="d-memory">
          ${btn('insight',`<span>${I('sparkles',17)} 排程偏好</span><h2>面试后，<br>多留 ${buffer} 分钟。</h2><small>${s.remember?'已记住':'暂未启用'} ${arrow}</small>${pal('sleepy')}`,'d-insight')}
          <div class="d-section"><h3>随记</h3><span>${I('lock-keyhole',14)} 仅自己可见</span></div>
          <div class="d-pages">${s.notes.map((n,i)=>btn('memoryNote:'+i,`<time>${esc(n.when)} ${arrow}</time><p>${esc(n.text)}</p>`,'d-page')).join('')||'<p>想留住的瞬间，都可以写在这里。</p>'}</div>
        </div>
        <div class="d-footer">${main('note','写一条随记','feather')}</div>`
    case 'settings':
      return `${head('偏好设置')}
        <div class="d-settings">
          ${tiny(s.quiet?'好，今天就等你来找我。':'什么时候聊，你说了算。')}
          <div class="d-group">
            ${switchRow('toggle:quiet','今天先别问我','暂停主动问候，保留日程提醒',s.quiet)}
            ${tile('bell','提醒与免打扰','reminders')}${tile('clock-3','可安排时段','hours')}
            ${tile('calendar-days','日历与权限','permissions')}
          </div>
          <div class="d-group">${tile('book-open','我的记忆','memory')}${tile('shield-check','隐私与数据','privacy')}${tile('heart','重新认识搭子','welcome')}</div>
        </div>
        <div class="d-footer">${main('home','回到首页')}</div>`
    case 'empty':
      return `${head('12 月 '+s.day+' 日',ib('month','calendar-days','查看月历','d-round'))}
        <div class="d-blank">
          <div class="d-blank-art"><div class="d-calendar"><span>12 月</span><b>${s.day}</b></div>${pal()}</div>
          <h1>这天还是空白的。</h1>
          <p>想安排一点什么，<br>或者就这样留白，都可以。</p>
        </div>
        <div class="d-footer">${main('capture','记一件事','plus')}${link('inbox','看看待安排的事')}</div>`
  }
}
