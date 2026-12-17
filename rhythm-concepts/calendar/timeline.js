// One coordinate system for event placement, pinch zoom and tap-to-add.
// The first pixel in .rc-time-col is midnight, with no top safe area.
function rcTimeline(s, dates) {
  const hourPx = Math.max(50, Math.min(142, Number(s.hourPx) || 82))
  const height = 24 * hourPx
  const px = minutes => minutes * hourPx / 60
  const week = dates.length === 7
  const single = dates.length === 1
  const gutter = week ? 46 : 48
  const columnWidth = ((week ? 765 : 390) - gutter) / dates.length
  const current = 15 * 60 + 30
  const today = dates.indexOf(RC_TODAY)
  const time = m => m === 1440 ? '24:00' : rcTime(m)
  const number = x => Number(x.toFixed(3))

  // A collision group can borrow the full day width once all lanes clear.
  // Reserve a legible hit area even when a short event is zoomed far out.
  function layout(iso) {
    const floor = week ? 18 : 21
    const rows = []
    for (const item of rcEvents(s, iso)) {
      if (item.allDay || !(item.len > 0)) continue
      const begin = Math.max(0, item.start)
      const end = Math.min(1440, item.start + item.len)
      if (!(end > begin)) continue
      const top = Math.min(px(begin), height - floor)
      const bottom = Math.max(px(end), top + floor)
      rows.push({item, begin, end, top, bottom})
    }
    rows.sort((a, b) => a.top - b.top || b.bottom - a.bottom || a.begin - b.begin)
    let groupEnd = -1, lanes
    for (const row of rows) {
      if (row.top >= groupEnd) lanes = []
      groupEnd = Math.max(groupEnd, row.bottom)
      const free = lanes.findIndex(lane => lane[lane.length - 1].bottom <= row.top)
      row.lane = free < 0 ? lanes.length : free
      if (free < 0) lanes.push([])
      lanes[row.lane].push(row)
      row.lanes = lanes
    }
    // Widen later events into adjacent free lanes within a long overlap.
    for (const row of rows) {
      row.span = 1
      for (let j = row.lane + 1; j < row.lanes.length; j++) {
        if (row.lanes[j].some(other => other.top < row.bottom && row.top < other.bottom)) break
        row.span++
      }
    }
    return rows
  }

  function block(row) {
    const {item, top, bottom, lane, lanes, span, begin, end} = row
    const width = columnWidth * span / lanes.length
    const h = bottom - top
    const category = ['work','life','health','social'].includes(item.category) ? item.category : 'work'
    const stamp = time(begin) + '–' + time(end)
    const place = item.place ? String(item.place) : ''
    const name = rcEsc(item.title)
    const room = h >= 43 && width >= 78
    const wide = width >= 216
    const classes = ['rc-time-event', 'rc-' + category]
    if(item.done)classes.push('rc-done')
    if (width < 124) classes.push('rc-time-slim')
    if (width < 78) classes.push('rc-time-narrow')
    if (h < 31) classes.push('rc-time-tiny')
    let lines = `<strong>${name}</strong>`
    if (room) {
      classes.push('rc-time-stacked')
      if (h >= 65) classes.push('rc-time-tall')
      lines += `<small>${width >= 90 ? stamp : time(begin)}${place && wide ? '　·　' + rcEsc(place) : ''}</small>`
      if (place && !wide && h >= 65) lines += `<small>${rcEsc(place)}</small>`
    } else if (wide) {
      lines += `<small>${stamp}</small>`
    }
    const label = [item.title, stamp, place].filter(Boolean).join('，')
    const button = rcBtn('event:' + item.id, lines, classes.join(' '), label)
    const style = `top:${number(top)}px;height:${number(h)}px;left:${number(100 * lane / lanes.length)}%;width:${number(100 * span / lanes.length)}%`
    return `<div class="rc-time-slot" style="${style}">${button}</div>`
  }

  const hours = Array.from({length:25}, (_, i) =>
    `<div class="rc-time-hour" style="top:${i * hourPx}px"><time>${time(i * 60)}</time></div>`
  ).join('')
  const columns = dates.map(iso => {
    const selected = !single && iso === s.date ? ' rc-time-selected' : ''
    const now = iso === RC_TODAY ? `<i class="rc-time-line" style="top:${px(current)}px"></i>` : ''
    return `<div class="rc-time-col${selected}" data-iso="${rcEsc(iso)}">${layout(iso).map(block).join('')}${now}</div>`
  }).join('')
  const clock = today >= 0 ? `<time class="rc-time-now" style="top:${px(current)}px">${time(current)}</time>` : ''
  const mode = single ? 'rc-time-single' : week ? 'rc-time-week' : 'rc-time-pair'
  return `<div class="rc-time-scroll ${mode}" style="--rc-gutter:${gutter}px">
    <div class="rc-time-canvas" style="height:${height}px${s.preview?';transform:translateY(-'+s.topHour*hourPx+'px)':''}">${hours}${columns}${clock}</div>
  </div>`
}
