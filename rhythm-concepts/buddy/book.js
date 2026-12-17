// Standalone print layout. Screen markup comes from the same renderer as the prototype.
function buddyBook(){
 const b=brands.D
 const count=chapters.length+4
 const spread=chapters.map(([title,sub,rows],i)=>({title,sub,rows,n:i+4}))
 const pageOf=key=>spread.find(c=>c.rows.some(([k])=>k===key))?.n||count
 const href=n=>'#buddy-folio-'+n
 const sheet=(n,style,content)=>`<section class="folio ${style}" id="buddy-folio-${n}">${content}</section>`
 const top=(n,title,sub)=>`<div class="bb-head">
   <h1>${title}</h1><p>${sub}</p>
   <a href="${href(n===2?1:2)}">${logo(21)} Rhythm<span>·</span>${n===2?'封面':'目录'}</a>
   <small>${pad(n)}<span>/</span>${pad(count)}</small></div>`
 const fig=k=>{
   const p=catalog[k]
   return `<figure class="bb-figure"><div class="bb-sample">${frame(k)}</div>
    <figcaption><h2><span>${pad(p.n)}</span>${p.name}</h2><p>${p.desc}</p></figcaption></figure>`
 }
 function cover(){
   return sheet(1,'bb-cover',`
    <div class="bb-intro">
     <div class="bb-word">${logo(44)}Rhythm<span>.</span></div>
     <div class="bb-lead">
      <small>iOS 应用设计</small>
      <h1>搭子</h1>
      <h2>一天的安排，<br>从一句问候开始。</h2>
      <p>面试刚结束，想先休息一会儿？<br>和搭子商量一下，给自己多留点时间。<br>点开日历，看看今天还有哪些安排。</p>
     </div>
     <a href="${href(2)}" class="bb-enter">${pages.length} 个界面与状态<span></span>查看目录 ${I('arrow-right',21,2)}</a>
    </div>
    <a class="bb-hero" href="${href(pageOf('home'))}" aria-label="转到首页设计">${frame('home')}</a>
    <a class="bb-hero" href="${href(pageOf('month'))}" aria-label="转到日历设计">${frame('month')}</a>`)
 }
 function index(){
   const contents=[...spread,{n:count,title:'横屏与竖屏',rows:[['week']]}]
   const rows=Math.ceil(contents.length/2)
   return sheet(2,'bb-index',`${top(2,'界面目录',`${pages.length} 个界面与状态，按使用场景分组。点选章节可直接翻页。`)}
    <a class="bb-toc-spec" href="${href(3)}"><b>03</b><strong>设计规范</strong><span>颜色、文字层级、角色与日程组件</span>${I('arrow-right',25)}</a>
    <div class="bb-toc" style="--bb-index-rows:${rows}">
     ${contents.map(({title,n,rows:items})=>`<a href="${href(n)}">
       <b>${pad(n)}</b><div><h2>${title}</h2>
       <p>${items.map(([k])=>catalog[k].name).join('　·　')}${n===count?'　·　切换与日期导航':''}</p></div>${I('arrow-up-right',20,1.8)}
     </a>`).join('')}
    </div>`)
 }
 function spec(){
   const type=[['聊得怎么样？','首页问候',28],['16:00','票根时间',23],['整理面试笔记','任务名称',17],['30 分钟','辅助信息',13]]
   const cat=[['工作','#8262d5','#ede6ff','#503096'],['生活','#f4aa23','#fff2b9','#8c4412'],['运动','#24ac87','#d4f7ed','#11644c'],['会面','#ff7650','#ffe5df','#a6341d']]
   return sheet(3,'bb-spec',`${top(3,'设计规范','搭子提出建议，用户决定是否调整。')}
   <div class="bb-specgrid">
    <div>
     <div class="bb-rule">
      <h2>界面用色</h2>
      <div class="bb-palette">${b.color.map((x,i)=>`<div><i style="background:${x}"></i><b>${b.roles[i]}</b><small>${x}</small></div>`).join('')}</div>
     </div>
     <div class="bb-rule">
      <h2>文字层级<small>苹方 · Helvetica Neue</small></h2>
      ${type.map(([example,label,pt])=>`<div class="bb-text"><strong style="font-size:${pt}px">${example}</strong><span>${label}</span><small>${pt} pt</small></div>`).join('')}
     </div>
     <div class="bb-rule">
      <h2>圆角与触控</h2>
      <div class="bb-geometry">
       <div><i>${I('calendar-days',23,2)}</i><span>触控区域<b>44 × 44 pt</b></span></div>
       <div><i></i><span>面板圆角<b>${b.radius} pt</b></span></div>
      </div>
      <p>日历工具按钮保留足够的触控空间。切换视图时，内容在 220 毫秒内放大至原尺寸。开启「减弱动态效果」后直接显示结果。</p>
     </div>
    </div>
    <div>
     <div class="bb-rule">
      <h2>角色与对话</h2>
      <div class="vD bb-chat"><span>${buddy()}</span><div class="d-dialog">面试结束啦！<br>聊得怎么样？</div></div>
      <p>搭子一次只问一个问题。点「晚点聊」后收起追问，下一项日程仍可打开。</p>
     </div>
     <div class="bb-rule">
      <h2>下一项日程</h2>
      <div class="vD bb-ticket"><div class="d-ticket"><span class="d-time"><small>接下来</small><b>16:00</b></span><i></i><span class="d-col"><b>整理面试笔记</b><small>30 分钟</small></span>${I('chevron-right',17,2)}</div></div>
      <p>先看开始时间，再看任务和时长。点整张票根就能进入详情，开始专注或调整时间。</p>
     </div>
     <div class="bb-rule">
      <h2>日历分类</h2>
      <div class="bb-categories">${cat.map(([name,bar,tint,title])=>`<span style="background:${tint};color:${title};border-color:${bar}">${name}</span>`).join('')}</div>
      <p>同一类日程在月历、时间轴和列表中使用同一种颜色。切到「详细信息」，可以直接看见日程标题。</p>
     </div>
    </div>
   </div>`)
 }
 function week(){
   const steps=[['查看整周','在月视图或日视图中横过手机，打开所选日期所在的一周。'],
    ['查找空档','左右滑动切换周，上下滚动浏览时间。双指缩放可改变每小时占用的高度。'],
    ['回到竖屏','转回竖屏，恢复原来的视图。若点选了周历顶部的某天，竖屏会显示那天的时间轴。']]
   return sheet(count,'bb-week',`${top(count,'横屏与竖屏','横过手机看整周，转回竖屏继续查看当天安排。')}
    <div class="bb-sides">
     <div class="bb-across">${fig('week')}
      <div class="bb-actions">${steps.map(([key,text],i)=>`<div><span>${I(['calendar-range','clock-3','calendar-days'][i],23)}</span><b>${key}</b><p>${text}</p></div>`).join('')}</div>
     </div>
     ${fig('day')}
    </div>`)
 }
 return `<article class="buddy-book">${cover()}${index()}${spec()}
   ${spread.map(({title,sub,n,rows})=>sheet(n,'bb-chapter',top(n,title,sub)+`<div class="bb-sides">${rows.map(([k])=>fig(k)).join('')}</div>`)).join('')}
   ${week()}</article>`
}
