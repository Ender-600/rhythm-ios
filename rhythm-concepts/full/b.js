function viewB(k, s) {
  const glyph = (name, size = 20) => I(name, size, 1.85)
  const icon = (to,name,copy,css='') => ib(to,name,copy,`b-ic ${css}`,21,1.85)
  const arrow = glyph('chevron-right',17)
  const lock = glyph('lock-keyhole',14)
  const top = (name, trailing = '', back = 'back') => `<div class="b-head">${icon(back,'chevron-left','返回')}<b>${name}</b><div class="b-side">${trailing}</div></div>`
  const title = (name, lead='') => `<div class="b-title"><h1>${name}</h1>${lead?`<p>${lead}</p>`:''}</div>`
  const major = (to,html) => btn(to, html, 'b-major')
  const minor = (to,html) => btn(to, html, 'b-minor')
  const base = (html,css='') => `<div class="b-foot ${css}">${html}</div>`
  const words = (primary,secondary) => `<span class="b-words"><b>${primary}</b><small>${secondary}</small></span>`
  const symbol = (name,c=0) => `<span class="b-symbol b-hue-${c}">${glyph(name,21)}</span>`
  const row = (key,ico,main,sub,number=0,tail=arrow) => btn(key,symbol(ico,number)+words(main,sub)+tail,'b-line')
  const toggle = yes=>`<span class="b-toggle ${yes?'b-on':''}" aria-label="${yes?'已开启':'已关闭'}"><i></i></span>`
  const mark = checked=>`<span class="b-check ${checked?'b-checked':''}">${checked?I('check',15,2.8):''}</span>`
  const label = text=>`<h3 class="b-section">${text}</h3>`
  const privacy = caption=>btn('privacy',lock+caption,'b-privacy')
  const t = s.task, list = s.tasks.filter(v=>!v.deleted).sort((a,b)=>a.start-b.start)
  const tone = x=>`b-hue-${x.done?0:x.id>3?4:x.id}`
  const activity = (x,where='task:'+x.id)=>row(where,x.icon,esc(x.title),range(x),x.done?0:x.id>3?4:x.id)
  const brand = `<span class="b-brand">${logo(27)} Rhythm</span>`
  const capture = btn('capture',wave(21)+'说一句','b-talk')
  const block = x=>`<div class="b-row"><time>${clock(x.start)}</time>
     ${btn('task:'+x.id,`<span class="b-name">${glyph(x.icon,17)}<b>${esc(x.title)}</b>${x.done?I('check',16,2.5):x.pin?lock:''}</span><span>${range(x)}${x.id===2?' · 会议室 A':''}</span>`,`b-block ${tone(x)}`)}</div>`
  const days = `<div class="b-days">${Array.from('一二三四五六日',(name,i)=>btn('day:'+(14+i),`<small>${name}</small><b>${14+i}</b>`,14+i===s.day?'b-selected':'','12 月 '+(14+i)+' 日 周'+name)).join('')}</div>`
  const item = (key,ico,main,sub,c,off=false) => btn(key,mark(!off)+symbol(ico,c)+words(main,sub)+(key==='changeCapture'?glyph('pen-line',18):''),`b-line b-review ${off?'b-off':''}`)
  const waveArt = `<div class="b-sound" aria-hidden="true">${Array.from({length:47},(_,i)=>{
    const f=1-Math.abs(i-23)/23
    const bar=8+Math.round((Math.abs(Math.sin(i*1.77)+Math.sin(i*.36)*.68)*50+23)*f)
    return `<i style="height:${bar}px;animation-delay:-${(i*.13).toFixed(2)}s"></i>`
  }).join('')}</div>`
  const ticks = (count,kind) => Array.from({length:count},(_,i)=>`<i class="${i%5?'':'b-long'}" style="transform:rotate(${360*i/count}deg)${kind?' translateY(-126px)':''}"></i>`).join('')
  const dayArt = (empty=false)=>`<div class="b-illustration ${empty?'b-bare':''}" aria-hidden="true">
    <div class="b-plan-art">
      <div class="b-art-title"><strong>${empty?s.day:17}</strong>${Array.from({length:7},(_,i)=>`<i class="${i===3?'b-current':''}"></i>`).join('')}</div>
      <div class="b-art-body">${['video','notebook-pen','users'].map((icon,i)=>`<div><time>${['14:30','16:00','17:00'][i]}</time><span class="b-hue-${[3,1,2][i]}">${empty?'':glyph(icon,17)+'<b></b>'}</span></div>`).join('')}</div>
      <div class="b-art-now"></div>
    </div>
    <div class="b-art-badge">${empty?I('plus',42,2):wave(41)}</div>
    <div class="b-art-stamp">${empty?glyph('sun',28):I('check',30,2.7)}</div>
  </div>`
  switch(k){
    case 'home':
      return `<div class="b-top">${btn('month','12 月'+I('chevron-down',19,2.4),'b-month')}
        <div>${icon('settings','settings-2','设置')}${icon('chat','message-circle','聊聊面试')}${icon('memory','book-open-text','我的记忆')}${ib('capture','plus','新建日程','b-add',24,2.15)}</div></div>
        ${days}
        <div class="b-grid">${list.filter(x=>x.start<930).map(block).join('')}
          <div class="b-now"><strong>15:30</strong><i></i></div>
          ${!s.asked&&!s.quiet&&s.checkIn&&s.upcoming.some(x=>!x.pin)?`<div class="b-ask">${btn('tired',logo(18)+'<b>面试刚结束，再歇 '+(s.remember?s.buffer:15)+' 分钟？</b>'+I('arrow-up-right',17,2),'b-offer')}${ib('later','x','稍后再说','b-skip',16)}</div>`:''}
          ${list.filter(x=>x.start>=930).map(block).join('')}
          ${list.length?'':btn('capture','加一件事'+glyph('plus'),'b-minor')}
        </div>
        <div class="b-bottom">${btn('inbox',`${glyph('inbox')} 待安排 <span>${s.backlog.length}</span>`,'b-inbox')}${capture}</div>`
    case 'welcome':
      return `<div class="b-hello">${brand}${icon('home','x','直接进入日程')}</div>${dayArt()}
        <div class="b-greet"><h1>说出计划，<br>把时间排好。</h1><p>一次说几件事也可以。Rhythm 会找出日程里的空档，等你确认再安排。</p></div>
        ${base(privacy('先了解数据如何保存在本机')+major('permissions','开始使用 '+glyph('arrow-right')),'b-stack')}`
    case 'day': {
      const start=Math.min(840,...list.map(x=>Math.floor(x.start/60)*60))
      const end=Math.max(1200,...list.map(x=>Math.ceil((x.start+x.len)/60)*60))
      const span=end-start
      return `${top('当日清单',icon('search','search','搜索')+icon('month','calendar-days','月历'))}
        <div class="b-day-title"><h1>12 月 ${s.day} 日</h1>${btn('week','周视图 '+glyph('chevron-right',14),'b-chip')}</div>
        <div class="b-day-track">
          <div class="b-hours">${[start,start+Math.floor(span/180)*60,end-Math.floor(span/180)*60,end].map(hour=>`<span>${clock(hour)}</span>`).join('')}</div>
          <div class="b-day-lane">${list.map(x=>`<i class="${tone(x)}" style="left:${(x.start-start)/span*100}%;width:${x.len/span*100}%"></i>`).join('')}<b style="left:${(930-start)/span*100}%"></b></div>
        </div>
        <div class="b-pad b-grow">${label('今天 · '+list.length+' 项')}${list.map(x=>btn('task:'+x.id,
          `<span class="b-date-time"><b>${clock(x.start)}</b><small>${clock(x.start+x.len)}</small></span><i class="b-event-line ${tone(x)}"></i>`+
          words(esc(x.title),x.done?'已完成':x.pin?'时间固定':x.len+' 分钟 · 可调整')+(x.done?glyph('circle-check',18):x.pin?lock:arrow),'b-line b-day-item')).join('')}
        </div>${base(minor('startRest',glyph('coffee',18)+' 休息 5 分钟')+capture)}`
    }
    case 'inbox':
      return `${top('待安排',icon('search','search','搜索')+icon('capture','plus','新建任务'))}
        ${title(s.backlog.length?'找个空档':'都安排好了',s.backlog.length?'选一件事，先看看能排在几点。':'新任务可以先放在这里，等有空再安排。')}
        <div class="b-pad b-grow">${s.backlog.length?
          s.backlog.map((text,i)=>row('pick:'+i,text.includes('邮件')?'send':'map-pin',esc(text),text.includes('邮件')?'预计 15 分钟':'预计 10 分钟',text.includes('邮件')?1:3,glyph('arrow-up-right',20))).join(''):dayArt(true)}
          ${s.next&&s.backlog.length?`<div class="b-slots">${label('接下来的日程')}${s.upcoming.slice(0,2).map(block).join('')}</div>`:''}
        </div>
        ${base(minor('day','查看全天')+capture)}`
    case 'detail': {
      const short=t.done?'已完成':t.pin?'时间固定':'时间灵活'
      const first=Math.max(0,Math.floor((t.start-30)/30)*30)
      const hours=Math.max(2,Math.ceil((t.start+t.len+10-first)/60))
      return `${top('日程详情',icon('edit','pen-line','编辑')+icon('delete','trash-2','删除'))}
        <div class="b-pad">
          <div class="b-topic">${symbol(t.icon,t.id)} ${short}</div><h1 class="b-detail-name">${esc(t.title)}</h1>
          ${btn('edit',`${glyph('calendar-days',18)} 今天 · ${range(t)} ${arrow}`,'b-date-edit')}
          <div class="b-ruler">
            <div class="b-ruler-numbers"><time>${clock(first)}</time><time>${clock(first+hours*30)}</time><time>${clock(first+hours*60)}</time></div>
            <div class="b-ruler-axis"></div>
            <div class="b-ruler-lane"><span class="${tone(t)}" style="left:${(t.start-first)/(hours*60)*100}%;width:${t.len/(hours*60)*100}%"><b class="${t.len<26?'b-outside':''}">${t.len} 分钟</b></span></div>
          </div>
          ${label(t.id===1?'第一步':'备注')}<p class="b-detail-copy">${esc(t.info||'暂时没有备注')}</p>
          ${t.pin?`<div class="b-fixed">${lock} 自动排程会避开这段时间</div>`:row('snooze','clock-3','稍后再做','给这件事换个时间')}
        </div>
        ${base(t.done?minor('reopen','撤销完成')+(t.id===0?major('chat','聊聊面试 '+glyph('message-circle',19)):major('day','查看全天')):minor('finish',glyph('check',18)+' 已完成')+major('startFocus',glyph('play',17)+' 开始专注'))}`
    }
    case 'listening':
      return `${top('语音添加',icon('privacy','lock-keyhole','隐私设置'))}
        <div class="b-live"><span><i></i> 正在听 · 语音示例</span><h1>${esc(s.transcript||'今晚八点读书半小时，明早提醒我回邮件。')}</h1></div>
        ${waveArt}
        <div class="b-live-actions">${icon('capture','keyboard','改用键盘','b-round')}${btn('review',glyph('square',23),'b-stop','停止并预览')}${icon('back','x','取消','b-round')}</div>
        <p class="b-live-foot">点中间的按钮，预览识别结果</p>`
    case 'review': {
      const count=s.second&&!s.fromText?2:1
      return `${top('添加预览',icon('home','x','取消添加'))}${title(`识别到 ${s.fromText?1:2} 件事`)}
        <div class="b-pad b-grow">
          <div class="b-quote">${s.fromText?glyph('keyboard'):wave(20)}<p>${esc(s.transcript||s.captureTitle)}</p></div>
          ${label('今天 · 12 月 17 日')}
          ${item('changeCapture','book-open',esc(s.captureTitle),range({start:s.captureStart,len:s.captureLen}),1)}
          ${s.fromText?'':label('明天 · 12 月 18 日')+item('toggle:second','send','给小林回邮件','09:00 – 09:15',2,!s.second)}
        </div>
        ${base(btn('changeCapture',glyph('clock-3',17)+' 修改时间','b-text')+major('saveCapture',`确认添加 ${count} 项`),'b-stack')}`
    }
    case 'plan': {
      const {before,after}=s.plan, delta=before?after.start-before.start:0
      const fixed=list.find(x=>x.pin&&!x.done&&x.id!==after.id)
      const isNote=after.id===1&&before
      const headline=!before?'安排到今天':delta>0?`推迟 ${delta} 分钟`:delta<0?`提前 ${-delta} 分钟`:'时间不变'
      return `${top('排程预览',icon('home','x','关闭'))}
        ${title(headline,isNote&&delta>0?'面试刚结束，给自己留点休息时间。':'确认后，才会写进日程。')}
        <div class="b-pad b-grow">
          <div class="b-change-title">${glyph(after.icon||'calendar',19)} <b>${esc(after.title)}</b></div>
          ${before?`<div class="b-change b-old"><span>原来</span><del>${range(before)}</del></div>`:''}
          <div class="b-change b-new"><span>建议</span><b>${range(after)}</b></div>
          ${fixed?`<div class="b-fixed">${lock} ${clock(fixed.start)} ${esc(fixed.title)}保持不变</div>`:''}
          ${isNote&&delta>0?row('toggle:remember','history','记住这个偏好',`下次面试后也留出 ${s.remember?s.buffer:15} 分钟`,0,toggle(s.remember)):''}
        </div>
        ${base((fixed?btn('conflict','试试改到 '+clock(fixed.start)+' '+arrow,'b-text'):'')+major('applyPlan',before?'确认调整':'加入今天的日程'),'b-stack')}`
    }
    case 'focus':
      return `${top('专注中',icon('reminders','bell-off','提醒设置'))}
        <div class="b-focus-intro">${symbol(t.icon,t.id)}<h1>${esc(t.title)}</h1></div>
        <div class="b-face"><div class="b-ticks" aria-hidden="true">${ticks(60,true)}</div><span>剩余时间</span><strong data-timer>${s.timerText}</strong><small>共 ${Math.min(t.len,25)} 分钟</small></div>
        <p class="b-prompt">${t.id===1?'先写下一个回答得好的问题。':'一次只做这一件事。'}</p>
        ${base(minor('pauseTimer',glyph('pause',18)+' 暂停')+major('finish',glyph('check',19)+' 完成'))}`
    case 'rest':
      return `${top('休息中',icon('stopTimer','x','结束休息'))}
        <div class="b-rest"><div class="b-petals" aria-hidden="true">${Array.from({length:18},(_,i)=>`<i style="transform:rotate(${i*10}deg)"></i>`).join('')}</div>
        <div class="b-breathe">${glyph('wind',23)}<strong data-timer>${s.timerText}</strong><small>休息 5 分钟</small></div></div>
        <h1 class="b-ease">慢慢呼吸。</h1><p class="b-ease-copy">放松肩膀，看看远处。</p>
        <div class="b-pad">${s.next?label('下一项')+activity(s.next):''}</div>
        ${base(minor('pauseTimer',glyph('pause',18)+' 暂停')+major('stopTimer','结束休息'))}`
    case 'chat':
      return `${top(brand,icon('settings','settings-2','设置'))}
        <div class="b-pad b-grow">
          <div class="b-interview">${symbol('video',0)}${words('产品经理面试','14:30 – 15:30 · 已结束')}${glyph('check',19)}</div>
          <div class="b-message">${logo(25)}<h1>刚才的面试，<br>聊得怎么样？</h1><p>还记得哪句话让你觉得自己答得不错吗？</p></div>
          ${row('note','smile','挺顺利的','趁现在记下一句',3)}
          ${row('tired','coffee','有点累了','看看接下来能不能晚点开始',1)}
        </div>
        ${base(minor('later','晚点再说')+major('note',wave(20)+' 说说感受'))}`
    case 'memory':
      return `${top('我的记忆',icon('settings','settings-2','设置'))}
        ${title('最近的随记')}
        <div class="b-pad b-grow">
          ${btn('insight',`<div>${logo(21)} 排程偏好 ${glyph('arrow-up-right',18)}</div><b>${s.remember?'面试后，多留 '+s.buffer+' 分钟':'按你的习惯安排'}</b><span>${s.remember?'安排下一件事时，先给你留出休息时间':'选择希望 Rhythm 记住的偏好'}</span>`,'b-insight')}
          ${s.notes.map((n,i)=>btn('memoryNote:'+i,`<time>${esc(n.when)} ${arrow}</time><span>${esc(n.text)}</span>`,'b-memo')).join('')||'<p class="b-empty-copy">还没留下随记。想记住什么，写一句就好。</p>'}
        </div>
        ${base(privacy('查看记忆与隐私设置')+major('note',glyph('pen-line',18)+' 写随记'),'b-stack')}`
    case 'settings':
      return `${top('设置')}${title('我的节奏')}
        <div class="b-pad b-grow">
          ${label('日常使用')}
          ${row('reminders','bell','提醒与问候','选择合适的时机',1)}
          ${row('hours','clock-3','可安排时段',s.openAt+' – '+s.closeAt,3)}
          ${row('toggle:quiet','bell-off','今天先别问我','暂停今天的主动提问',0,toggle(s.quiet))}
          ${row('permissions','calendar-days','日历与权限','连接日历、语音输入',2)}
          ${label('个人数据')}
          ${row('memory','book-open-text','我的记忆','随记和排程偏好',3)}
          ${row('privacy','shield-check','隐私与数据','查看本地数据的使用方式',0)}
        </div>${base(btn('welcome',logo(19)+' 重新查看使用介绍','b-text'))}`
    case 'empty':
      return `${top('12 月 '+s.day+' 日',icon('month','calendar-days','月历'))}
        ${dayArt(true)}
        <div class="b-empty"><h1>这一天还空着</h1><p>可以先加一件想做的事，<br>也可以让这一天留白。</p></div>
        ${base(minor('inbox',glyph('inbox',18)+' 待安排')+major('capture',glyph('plus',18)+' 添加日程'))}`
  }
}
