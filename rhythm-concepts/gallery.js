const board = document.querySelector('.studio')
const copy=[
  ['潮汐','把刚结束的事和下一件事放在同一屏。需要喘口气时，Rhythm 会帮你挪动有弹性的安排。','点「有点累了」，看看周会前能多留多久。'],
  ['时序','从日历上的空档开始。先看改动会落在哪个时段，固定会议保持原样，再决定是否采纳。','点黄色建议，预览调整，再试试撤销。'],
  ['留白','只看现在和下一件事。两场日程之间，留一点安静的时间。','试试「休息 5 分钟」，随时暂停或结束。'],
  ['搭子','面试刚结束，搭子就问一句。可以聊聊发生了什么，也可以让它今天安静一点。','点「超顺利」，留下一条具体的面试心得。'],
  ['日笺','把当天的日程和随记写在一页。回看一件事时，也能看见当时的想法。','写下一句面试心得，再切换到「我的随记」。']
]
const select = document.querySelectorAll('[data-index]')
let active = location.hash && /^#[1-5]$/.test(location.hash) ? +location.hash.slice(1)-1 : -1
const narrow = matchMedia('(max-width: 1000px)')
function reflow(){
  const single = active>=0 || narrow.matches, index=single?Math.max(0,active):-1
  board.classList.toggle('single',single)
  board.querySelectorAll('.sample').forEach((el,i)=>el.hidden=single&&index!==i)
  select.forEach(el=>el.setAttribute('aria-pressed',Number(el.dataset.index)===index))
  if(single){
    const detail=board.querySelector('aside')
    detail.querySelector('.edition').textContent=`0${index+1}  /  05`
    detail.querySelector('h1').textContent=copy[index][0]
    detail.querySelector('p').textContent=copy[index][1]
    detail.querySelector('.sample-action').textContent=copy[index][2]
  }
  const small=innerWidth<740
  const z=single?small?Math.min(1,(innerWidth-16)/390):Math.min(1,Math.max(.68,(innerHeight-145)/820)):
   Math.min(1.1,(innerWidth*.945-4*innerWidth*.016)/1950,Math.max(.52,(innerHeight-198)/820))
  board.style.setProperty('--size',z)
}
select.forEach(button=>button.addEventListener('click',()=>{
  active=Number(button.dataset.index)
  history.replaceState(null,'',location.pathname+(active<0?'#all':`#${active+1}`))
  reflow()
}))
board.querySelector('.reset').addEventListener('click',()=>location.reload())
addEventListener('resize',reflow)
reflow()
