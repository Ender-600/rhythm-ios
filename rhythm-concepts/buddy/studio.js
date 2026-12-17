const studio=document.getElementById('bd-studio')
if(location.hash==='#book')studio.innerHTML=buddyBook()
else startStudio(studio)
function startStudio(root){
 const html=(nav,txt,cls='',label='')=>`<button type="button" data-nav="${nav}" class="${cls}"${label?` aria-label="${label}"`:''}>${txt}</button>`
 const $=selector=>root.querySelector(selector)
 const all=selector=>[...root.querySelectorAll(selector)]
 const modes=[['play','交互原型','smartphone'],['atlas','全部界面','layout-grid'],['guide','设计规范','book-open']]
 const card=k=>`<span>${pad(catalog[k].n)}</span>${catalog[k].name}`
 const wide=matchMedia('(min-width:1000px)')
 const small=matchMedia('(max-width:720px)')
 const side=sections.map(([g,,rows],i)=>`<section data-section="${i}"><h3>${g}</h3>${rows.map(([k])=>html('go:'+k,card(k),'bd-item')).join('')}</section>`).join('')
 root.className='bd-work'
 root.innerHTML=`<aside class="bd-rail">
  ${html('reset',logo(28)+'Rhythm<span>.</span><i>搭子</i>','bd-brand','回到首页')}
  <div class="bd-shortcuts">${html('jump:home',I('message-circle-heart',17)+'首页')}${html('jump:month',I('calendar-days',17)+'日历')}</div>
  <label class="bd-search">${I('search',16)}<input type="search" aria-label="搜索设计稿" placeholder="查找 ${pages.length} 个界面"></label>
  <nav class="bd-list" aria-label="界面目录">${side}<p hidden>未找到对应界面</p></nav>
  ${html('reset',I('rotate-ccw',16)+'重新体验','bd-reset')}
 </aside>
 ${html('close','','bd-curtain','收起目录')}
 <div class="bd-workspace">
  <header class="bd-head">${html('menu',I('menu',21),'bd-menu','界面目录')}
    <div class="bd-tabs">${modes.map(([key,label,glyph])=>html('mode:'+key,I(glyph,16)+label)).join('')}</div>
    <div class="bd-pager">${html('step:-1',I('chevron-left',17),'','上一页')}<span></span>${html('step:1',I('chevron-right',17),'','下一页')}</div>
    ${html('reset',I('rotate-ccw',19),'bd-restart','重新体验')}
  </header>
  <div class="bd-stage">
   <div class="bd-play"><div class="bd-window"><div class="bd-device"></div></div><aside class="bd-notes" aria-live="polite"></aside></div>
   <div class="bd-drawings" hidden></div>
   <div class="bd-spec" hidden></div>
  </div>
  <div class="bd-mobile-nav">${html('step:-1',I('chevron-left',18),'','上一页')}${html('menu','界面目录','bd-now')}${html('step:1',I('chevron-right',18),'','下一页')}</div>
 </div>`
 let mode='play',key='',lastUrl=''
 const menuVisible=on=>root.classList.toggle('bd-open',on)
 function filter(){
   const q=$('.bd-search input').value.trim().toLowerCase()
   for(const group of all('[data-section]')){
     for(const button of group.querySelectorAll('button'))button.hidden=!(group.querySelector('h3').textContent+button.innerText).toLowerCase().includes(q)
     group.hidden=!group.querySelector('button:not([hidden])')
   }
   $('.bd-list p').hidden=!!$('[data-section]:not([hidden])')
 }
 $('.bd-search input').addEventListener('input',filter)
 function measure(){
   if(mode!=='play'||!key)return
   const w=$('.bd-play').clientWidth
   const h=$('.bd-play').clientHeight
   if(!w||!h)return
   const landscape=key==='week'||!!$('.bd-device .rc-wide')
   const pw=landscape?816:390,ph=landscape?390:820
   const info=!small.matches&&(!landscape||w>=1170)
   const reserve=info?(w>980?394:315):0
   const sc=Math.min(1,(w-reserve-(w<670?18:48))/pw,(h-(w<600||h<460?12:52))/ph)
   const box=$('.bd-window')
   box.classList.toggle('landscape',landscape)
   box.style.setProperty('--scale',Math.max(.28,sc))
   box.style.width=pw*sc+'px'
   box.style.height=ph*sc+'px'
   $('.bd-notes').hidden=!info||h<420
 }
 function fitAtlas(){
   for(const el of all('.bd-thumbnail')){
     if(el.clientWidth)el.style.setProperty('--thumb',el.clientWidth/(el.classList.contains('across')?816:390))
   }
 }
 function renderAtlas(){
   $('.bd-drawings').innerHTML=sections.map(([g,sub,rows],n)=>`<section id="board-${n}">
    <header><b>${pad(n+1)}</b><h2>${g}</h2><span>${sub}</span></header>
    <div class="bd-deck">${rows.map(([k])=>`<figure class="bd-leaf${k==='week'?' across':''}">
      <div class="bd-thumbnail${k==='week'?' across':''}">${frame(k)}</div>${html('jump:'+k,`<b>${card(k)}</b>`+I('expand',16),'bd-cover','体验'+catalog[k].name)}
      </figure>`).join('')}</div></section>`).join('')
 }
 function updateUrl(){
   const href='#'+mode+'/'+key
   if(href!==location.hash&&href!==lastUrl)history.replaceState(null,'',href)
   lastUrl=href
 }
 function highlight(){
   const item=$('[data-nav="go:'+key+'"]')
   for(const e of all('.bd-item.active'))e.classList.remove('active')
   item.classList.add('active')
   const list=$('.bd-list')
   const r=item.getBoundingClientRect(),b=list.getBoundingClientRect()
   if(r.bottom>b.bottom-8||r.top<b.top+16)list.scrollTop+=r.top-b.top-b.height*.36
 }
 function info(){
   const p=catalog[key]
   const related={
     home:['month','detail','chat','listening'],month:['year','monthMenu','day','week'],day:['dayMenu','detail','multi','week'],
     inbox:['capture','plan','search'],detail:['edit','focus','snooze','day'],chat:['note','plan','rest','memory'],memory:['note','insight','privacy'],
     welcome:['permissions','empty','home'],week:['month','day','multi']
   }[key]||sections[p.c][2].map(([k])=>k).filter(k=>k!==key).concat(isCalendar(key)?['month','day']:['home'])
   const unique=Array.from(new Set(related)).filter(k=>k!==key)
   return `<small><i></i>${p.group}</small><h1>${p.name}</h1><p>${p.desc}</p>
     <div class="bd-next"><h2>相关界面</h2>${unique.map(k=>html('jump:'+k,card(k)+I('arrow-up-right',15))).join('')}</div>
     <div class="bd-demo">${I('lock-keyhole',14)}本地示例，目录跳转会载入独立场景。</div>`
 }
 function change(k,force=false){
   if(!force&&key===k){measure();return}
   key=k
   const p=catalog[key]
   $('.bd-notes').innerHTML=info()
   $('.bd-pager span').textContent=pad(p.n)+' / '+pages.length
   $('.bd-now').innerHTML=card(key)+I('chevron-down',13)
   highlight()
   measure()
   updateUrl()
 }
 const app=mountBuddy($('.bd-device'),{change})
 function setMode(to){
   mode=to
   root.dataset.mode=to
   for(const el of all('.bd-tabs button'))el.setAttribute('aria-pressed',el.dataset.nav==='mode:'+to)
   $('.bd-play').hidden=to!=='play'
   $('.bd-drawings').hidden=to!=='atlas'
   $('.bd-spec').hidden=to!=='guide'
   $('.bd-stage').scrollTop=0
   if(to==='atlas'){
     if(!$('.bd-drawings').firstChild)renderAtlas()
     fitAtlas()
   }
   if(to==='guide'&&!$('.bd-spec').firstChild)$('.bd-spec').innerHTML=buddyGuide()
 }
 function jump(k,from='go'){
   if(!Object.hasOwn(catalog,k))return
   if(mode==='guide'||from==='jump')setMode('play')
   app.load(k)
   change(k,true)
   if(mode==='atlas')$('#board-'+catalog[k].c).scrollIntoView({block:'start'})
 }
 function navigate(raw){
   const [op,val]=raw.split(':')
   if(op==='menu'){menuVisible(true);highlight();return}
   menuVisible(false)
   if(op==='reset'){
     $('.bd-search input').value='';filter()
     jump('home','jump')
   }
   if(op==='go'||op==='jump')jump(val,op)
   if(op==='step')jump(pages[(catalog[key].n-1+Number(val)+pages.length)%pages.length].k)
   if(op==='mode'){
     setMode(val)
     if(val==='atlas')$('#board-'+catalog[key].c).scrollIntoView({block:'start'})
     if(val==='play'){app.calendar()?.render();measure()}
     updateUrl()
   }
 }
 function route(){
   const [m,k]=location.hash.slice(1).split('/')
   lastUrl=''
   setMode(modes.some(([mode])=>mode===m)?m:'play')
   app.load(Object.hasOwn(catalog,k)?k:'home')
   if(mode==='atlas')$('#board-'+catalog[key].c).scrollIntoView({block:'start'})
   updateUrl()
 }
 root.addEventListener('click',e=>{
   const hit=e.target.closest('[data-nav]')
   if(hit)navigate(hit.dataset.nav)
 })
 document.addEventListener('keydown',e=>{
   if(e.key==='Escape'&&root.classList.contains('bd-open')){menuVisible(false);return}
   if(mode!=='play'||e.target.matches('input,textarea,select')||isCalendar(key)||e.metaKey||e.ctrlKey||e.altKey)return
   if(e.key==='ArrowLeft'||e.key==='ArrowRight')navigate('step:'+(e.key==='ArrowLeft'?-1:1))
   if(e.key==='Escape')app.command('back')
 })
 window.addEventListener('hashchange',route)
 window.addEventListener('resize',()=>{measure();if(mode==='atlas')fitAtlas()})
 wide.addEventListener('change',()=>menuVisible(false))
 new ResizeObserver(measure).observe($('.bd-play'))
 route()
}
