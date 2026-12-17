function buddyGuide() {
  const link = (key, text) =>
    `<button type="button" class="bg-link" data-nav="jump:${key}">${text}${I('arrow-up-right', 16, 2)}</button>`
  const palette = ['页面底色','主操作','搭子','白色气泡','气泡投影'].map((name,i)=>[name,brands.D.color[i]])
  const samples = [
    [28, 680, '聊得怎么样？', '首页问候'],
    [23, 680, '16:00', '票根时间'],
    [17, 630, '整理面试笔记', '任务名称'],
    [13, 480, '30 分钟', '辅助信息']
  ]
  const events = [
    ['工作', '整理面试笔记', '16:00', '#8262D5', '#EDE6FF', '#503096'],
    ['生活', '取装裱照片', '15:30', '#F4AA23', '#FFF2B9', '#8C4412'],
    ['运动', '沿河慢跑', '18:30', '#24AC87', '#D4F7ED', '#11644C'],
    ['会面', '产品经理面试', '14:30', '#FF7650', '#FFE5DF', '#A6341D']
  ]
  const rules = [
    ['month', 'calendar-days', '月视图', '双指缩放切换紧凑、叠放和详细信息。选「列表」后，点日期可在月历下方看当天日程。'],
    ['day', 'clock-3', '日视图', '左右滑动换日，双指缩放时间轴。右上角可切换单日、多日或连续的日程列表。'],
    ['week', 'calendar-range', '横屏周视图', '在月视图或日视图中转到横屏，左右滑动换周。转回竖屏时，恢复原来的视图和缩放比例。']
  ]
  return `<article class="buddy-guide">
    <header class="bg-intro">
      <div class="bg-greeting vD" aria-hidden="true">
        <span class="bg-face">${buddy()}</span>
        <div class="d-dialog">面试结束啦！<br>聊得怎么样？</div>
      </div>
      <div class="bg-voice">
        <h2>先问感受，再提建议</h2>
        <p>面试结束后，搭子只问一句。选「有点累」就先预览新的时间，等用户确认再改。选「晚点聊」就收起提问，下一项安排仍留在首页。</p>
        <div class="bg-links">${link('home','查看首页')}${link('chat','查看对话')}${link('plan','查看安排预览')}</div>
      </div>
    </header>
    <div class="bg-sheet">
      <div class="bg-pair">
        <section>
          <h3>界面用色</h3>
          <div class="bg-palette">${palette.map(([role,color])=>
            `<div><i style="background:${color}"></i><span>${role}</span><code>${color}</code></div>`
          ).join('')}</div>
        </section>
        <section>
          <h3>文字层级 <small>苹方简体 · Helvetica Neue</small></h3>
          <div class="bg-type">${samples.map(([size,weight,example,role])=>
            `<div><span style="font-size:${size}px;font-weight:${weight}">${example}</span><small>${role}</small><code>${size} pt</code></div>`
          ).join('')}</div>
        </section>
      </div>
      <div class="bg-pair">
        <section>
          <h3>任务票根与输入</h3>
          <div class="bg-controls vD">
            <button type="button" class="d-ticket" data-nav="jump:detail">
              <span class="d-time"><small>接下来</small><b>16:00</b></span><i></i>
              <span class="d-col"><b>整理面试笔记</b><small>30 分钟</small></span>${I('chevron-right',17,2)}
            </button>
            <div class="d-input">
              <button type="button" class="d-speak" data-nav="jump:listening">${wave(24)}和我说说</button>
              <button type="button" class="d-round d-type" data-nav="jump:capture" aria-label="查看键盘输入">${I('keyboard',22)}</button>
            </div>
          </div>
          <p>票根高 86 pt，圆角 21 pt。虚线左侧是开始时间，右侧是任务和时长。语音和键盘共用一条输入栏。</p>
        </section>
        <section>
          <h3>日历分类色 ${link('day','查看日程')}</h3>
          <div class="bg-events">${events.map(([category,title,time,color,tint,ink])=>
            `<div>
              <div class="bg-event" style="background:${tint};color:${ink};border-color:${color}"><b>${title}</b><span>${time}</span></div>
              <div class="bg-category"><span>${category}</span><code>${color}</code></div>
            </div>`
          ).join('')}</div>
          <p>同一类别在月历、时间轴和列表中沿用同一种颜色。日程标题与时间保持可读，选中今天时用橙红色标出日期。</p>
        </section>
      </div>
      <section class="bg-rules">
        <h3>日历切换</h3>
        <div>${rules.map(([key,icon,title,text])=>
          `<section>${I(icon,24)}${link(key,title)}<p>${text}</p></section>`
        ).join('')}</div>
      </section>
      <section class="bg-feedback">
        <h3>触控与反馈</h3>
        <p>日历工具按钮保留 44 × 44 pt 的点按区域。切换视图时，内容从轻微缩小过渡到原尺寸，时长 220 毫秒。开启「减弱动态效果」后直接显示结果。</p>
      </section>
    </div>
  </article>`
}
