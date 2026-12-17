const root=document.getElementById('studio')
const Vs=Object.keys(brands)
const viewNames={compare:'对比',play:'交互原型',atlas:'全部界面',guide:'设计规范'}
const listed=(s)=>catalog[s.k]||catalog[s.k==='tomorrowPreview'?'custom':'day']
const element=(action,html,classname='',label='')=>`<button type="button" data-nav="${action}" class="${classname}" ${label?`aria-label="${label}"`:''}>${html}</button>`
function device(s,version=s.v,staticView=false){
 const state=version===s.v?s:{...s,v:version}
 const msg=s.alerts||s.toast
 return `<div class="phone v${version}" data-version="${version}" aria-label="${brands[version].name} · ${listed(s).name}" ${staticView?'inert':''}>${statusbar}<div class="display" data-screen="${s.k}">${contentFor(state)}</div>
 ${msg?`<div class="notify" role="status">${esc(msg)}${s.rollback&&s.toast?btn('undo','撤销'):ib('hide','x','关闭提示','',15)}</div>`:''}</div>`
}
const frame=(v,k)=>device(initial(v,k),v,true)
const cardIndex=(page)=>`<i>${pad(page.n)}</i>${page.name}`
const rowTitle=(v)=>`<span class="version-idx">${brands[v].num}</span>${brands[v].name}`
const palette=b=>`<div class="palette">${b.color.map((x,i)=>`<div><div style="background:${x}"></div><b>${b.roles[i]}</b><small>${x}</small></div>`).join('')}</div>`
function spec(v){
 const b=brands[v]
 return `<div class="sg-copy"><h2>${b.lead}</h2><p>${b.brief}</p>
 <div class="sg-rule"><h3>信息层级</h3><p>${b.nav}</p></div>
 <div class="sg-rule"><h3>界面用色</h3>${palette(b)}</div>
 <div class="sg-rule sg-numbers"><div><small>苹方 · 字号 pt</small><b>${b.font}</b></div><div><small>面板圆角 pt</small><b>${b.radius}</b></div><div><small>最小触控区 pt</small><b>44 × 44</b></div></div>
 <div class="sg-rule"><h3>动效与反馈</h3><p>${b.motion}</p></div>
 <div class="sg-rule"><h3>对话语气</h3><p>${b.tone} ${b.voice}</p></div></div>`
}
function book(v){
 const b=brands[v],foot=n=>`<footer class="pg-num"><span>${logo(24)} Rhythm　 /　${b.num} ${b.name}</span><span>${pad(n)}　 /　 14</span></footer>`
 const title=`<div class="print-label">${b.num}　/　${b.name}</div>`
 return `<article class="book guide-${v}">
 <section class="folio cover"><div class="cover-text"><strong>${logo(46)} Rhythm</strong><div><small>iOS　 /　 产品 & 交互设计</small><h1>${b.name}</h1><h2>${b.lead}</h2><p>${b.brief}</p></div>
 <div class="cover-count">12 组流程　　 36 个界面与状态　　 390 × 820 pt</div></div>
 <div class="cover-art">${frame(v,'home')}${frame(v,v==='B'?'plan':v==='C'?'day':'memory')}</div></section>
 <section class="folio design-spec">${title}<h1>设计规范与界面索引</h1>
 <div class="guide-layout">${spec(v)}<div class="table-contents">${chapters.map(([name,sub,rows],i)=>`<div><small>${pad(i+3)}</small><b>${name}</b><span>${rows.map(a=>a[1]).join(' · ')}</span></div>`).join('')}</div></div>${foot(2)}</section>
 ${chapters.map(([name,desc,rows],i)=>`<section class="folio chapter"><div class="chapter-title"><h1>${name}</h1><p>${desc}</p>${title}</div>
 <div class="triptych">${rows.map(([k])=>`<div class="leaf">${frame(v,k)}<div class="leaf-meta"><strong>${cardIndex(catalog[k])}</strong><p>${catalog[k].desc}</p></div></div>`).join('')}</div>
 ${foot(i+3)}</section>`).join('')}</article>`
}
let mode='compare',variant='B',state=initial('B'),isMenu=false,cleartime
const narrow=matchMedia('(max-width:919px)')
function route(){
 const [m,v,k]=location.hash.slice(1).split('/')
 mode=(Object.hasOwn(viewNames,m)||m==='book')?m:'compare'
 variant=Vs.includes(v)?v:'B'
 state=initial(variant,Object.hasOwn(catalog,k)?k:'home')
 directTimer()
 render({fresh:true})
}
function directTimer(){
 if(['focus','rest'].includes(state.k)&&mode!=='atlas')state.runTo=Date.now()+state.remain*1000
}
function controls(){
 const pills=(target,content,yes)=>element(target,content,yes?'chosen':'')
 return `<div class="switch-modes">${Object.entries(viewNames).map(([m,n])=>pills('mode:'+m,n,mode===m)).join('')}</div>`
}
function variants(){
 return `<div class="variants">${Vs.map(v=>element('variant:'+v,rowTitle(v),variant===v?'chosen':'')).join('')}</div>`
}
function side(p){
 return `<aside class="rail">
 <div class="rail-logo">${element('reset',logo(29)+'Rhythm','logotype','回到首页')}<em>iOS</em></div>
 <div class="rail-caption">界面目录 <span>36</span></div>
 <div class="rail-list">${chapters.map(([g,,rows],i)=>`<section><h4>${g}</h4>${rows.map(([k])=>element('go:'+k,cardIndex(catalog[k]),k===p.k?'active':'')).join('')}</section>`).join('')}</div>
 <div class="rail-base">${element('reset',I('rotate-ccw',15)+'重置体验')}</div>
 </aside>`
}
function compare(p){
 return `<div class="compare-grid">${(narrow.matches?[variant]:Vs).map(v=>`<section class="unit">
 ${element('open:'+v,rowTitle(v)+`<span>${brands[v].tag}</span>${I('expand',15)}`,'unit-title','放大体验'+brands[v].name)}
 ${device(state,v)}</section>`).join('')}</div>`
}
function play(p){
 const b=brands[variant]
 return `<div class="play-grid">${device(state)}<div class="play-about"><small>${b.num}　${b.name}　 /　${p.group}</small>
 <h1>${p.name}</h1><p>${p.desc}</p><div class="play-links">
 <h4>同组界面</h4>${chapters[p.c][2].map(([k])=>element('go:'+k,cardIndex(catalog[k])+I('chevron-right',16),p.k===k?'here':'')).join('')}</div>
 <div class="play-links"><h4>推荐体验路径</h4><div class="path">${b.flow.map(k=>element('go:'+k,catalog[k].name,p.k===k?'here':'')).join('')}</div></div>
 <div class="disclosure">语音、日历与提醒为本地模拟。切换目录会载入该界面的独立样例。</div></div></div>`
}
function album(p){
 return `<div class="atlas">${chapters.map(([group,sub,rows],i)=>`<section id="group-${i}"><div class="atlas-title"><h2>${pad(i+1)}　${group}</h2><span>${sub}</span></div>
 <div class="thumbs">${rows.map(([k])=>`<div class="thumb">${frame(variant,k)}${element('jump:'+k,cardIndex(catalog[k])+I('expand',14),'thumb-hit','查看'+catalog[k].name)}</div>`).join('')}</div></section>`).join('')}</div>`
}
function guide(){
 return `<div class="guide">${spec(variant)}<div class="poster">${frame(variant,'welcome')}${element('jump:welcome','从欢迎页开始'+I('arrow-right',18))}</div></div>`
}
function reflow(){
 const w=innerWidth-(narrow.matches?0:210)
 const isSmall=innerWidth<640
 const z=mode==='compare'&&!narrow.matches?Math.min(1,(w-100)/1170,Math.max(.53,(innerHeight-215)/820)):
 mode==='atlas'?Math.min(.9,(w-100)/(isSmall?390:1170)):mode==='guide'?.81:
 isSmall?Math.min(1,(w-22)/390,Math.max(.74,(innerHeight-127)/820)):Math.min(1,(w-120)/740,Math.max(.63,(innerHeight-161)/820))
 root.style.setProperty('--z',z)
}
function render(opt={}){
 const p=listed(state),prior=root.querySelector('.rail-list')?.scrollTop||0,was=root.querySelector('.stage')?.scrollTop||0
 if(mode==='book'){root.className='';root.innerHTML=book(variant);return}
 const active=document.activeElement?.dataset.do
 root.className='studio mode-'+mode+(isMenu?' show-rail':'')
 reflow()
 const context=mode==='guide'?'设计规范':mode==='atlas'?'全部界面':p.name
 const heading=`<div class="stage-heading"><div class="breadcrumb"><span>${({atlas:'36 个界面',guide:'iOS',compare:'同步对比',play:p.group})[mode]}</span><i>/</i><strong>${context}</strong></div>
 ${mode!=='compare'||narrow.matches?variants():''}
 ${mode==='guide'||mode==='atlas'?'':`<div class="pager">${element('step:-1',I('chevron-left',17),'','上个界面')}<span>${pad(p.n)} / 36</span>${element('step:1',I('chevron-right',17),'','下个界面')}</div>`}</div>`
 root.innerHTML=`${side(p)}${element('close','', 'scrim','关闭目录')}<div class="desk"><header class="desk-head">${element('menu',I('menu',22),'rail-open','界面目录')}${controls()}<small>${I('lock-keyhole',13)} 本地演示</small>
 ${element('reset',I('rotate-ccw',17),'reset-narrow','重置体验')}</header>
 ${heading}<div class="stage"><div class="canvas">${mode==='play'?play(p):mode==='guide'?guide():mode==='atlas'?album(p):compare(p)}
 ${mode==='compare'?`<div class="compare-caption"><span>${p.desc}</span><small>点按任一界面，三版同步跳转</small></div>`:''}</div></div></div>`
 const list=root.querySelector('.rail-list'),choice=list.querySelector('.active')
 list.scrollTop=prior
 if(choice&&(!opt.keep||opt.fresh)){
  const r=choice.getBoundingClientRect(),a=list.getBoundingClientRect()
  if(r.bottom>a.bottom||r.top<a.top)list.scrollTop+=r.top-a.top-a.height/2
 }
 if(mode==='atlas'&&opt.scrollTo)root.querySelector('#group-'+p.c)?.scrollIntoView({block:'start'})
 else if(opt.keep)root.querySelector('.stage').scrollTop=was
 if(active&&opt.keep&&document.querySelector('.phone'))root.querySelector(`.phone [data-do="${active}"]`)?.focus({preventScroll:true})
 if(state.alerts||state.toast){
  clearTimeout(cleartime);cleartime=setTimeout(()=>{root.querySelectorAll('.notify').forEach(x=>x.remove());state.toast='';state.alerts=''},3800)
 }
 const next='#'+mode+'/'+variant+'/'+p.k
 if(!opt.fresh&&location.hash!==next)history.replaceState(null,'',next)
}
function navigate(raw){
 const [op,part]=raw.split(':')
 if(op==='menu'||op==='close'){
  isMenu=op==='menu';root.classList.toggle('show-rail',isMenu);return
 }
 isMenu=false
 if(op==='mode')mode=part
 if(op==='reset'){state=initial(variant);mode='compare'}
 if(op==='open'||op==='variant'){variant=part;state.v=part;if(op==='open')mode='play'}
 if(op==='jump'||op==='go'||op==='step'){
   const page=listed(state)
   const k=op==='step'?pages[(page.n-1+Number(part)+pages.length)%pages.length].k:part
   if(mode==='guide'||op==='jump')mode='play'
   state=initial(variant,k);directTimer()
 }
 render({scrollTo:mode==='atlas'&&(op==='go'||op==='mode'||op==='variant')})
}
root.addEventListener('click',e=>{
 const go=e.target.closest('[data-nav]')
 if(go){navigate(go.dataset.nav);return}
 const target=e.target.closest('[data-do]')
 if(!target)return
 const action=target.dataset.do
 const before=state.k
 const old=target.closest('.phone').querySelector('.x-body')?.scrollTop
 variant=target.closest('.phone').dataset.version;state.v=variant
 if(action==='hide'){root.querySelectorAll('.notify').forEach(x=>x.remove());return}
 act(state,action)
 render({keep:state.k===before})
 if(old&&state.k===before)root.querySelectorAll('.x-body').forEach(x=>x.scrollTop=old)
})
root.addEventListener('input',e=>{
 const el=e.target,key=el.dataset.field
 if(!key)return
 const [group,field]=key.split('.'),dest=field?state[group]:state
 const prop=field||group
 dest[prop]=el.type==='number'?el.valueAsNumber:el.type==='time'&&['start','end'].includes(prop)?fromClock(el.value):el.value
 root.querySelectorAll('[data-field="'+key+'"]').forEach(x=>{if(x!==el)x.value=el.value})
 if(key==='query')root.querySelectorAll('.x-results').forEach(x=>x.innerHTML=results(state))
 if(['openAt','closeAt'].includes(key))root.querySelectorAll('.x-band strong').forEach(x=>x.textContent=state.openAt+' – '+state.closeAt)
})
document.addEventListener('keydown',e=>{
 if(isMenu&&e.key==='Escape'){navigate('close');return}
 if(e.target.matches('input,textarea,select')||e.metaKey||e.altKey||e.ctrlKey)return
 if(e.key==='ArrowLeft'||e.key==='ArrowRight')navigate('step:'+(e.key==='ArrowLeft'?-1:1))
 if(e.key==='Escape'&&mode==='play')navigate('mode:compare')
})
addEventListener('resize',reflow)
narrow.addEventListener('change',()=>render())
addEventListener('hashchange',route)
setInterval(()=>{
 if(!state.runTo||!['focus','rest'].includes(state.k))return
 sync(state)
 if(!state.remain){
  act(state,state.kind==='rest'?'stopTimer':'finish')
  render()
 }else root.querySelectorAll('.unit [data-timer],.play-grid [data-timer]').forEach(x=>x.textContent=state.timerText)
},330)
route()
