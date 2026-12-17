(() => {
'use strict'
const root = document.getElementById('rhythm-living')
const icons = /* ISC License

Copyright (c) 2026 Lucide Icons and Contributors

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

---

The following Lucide icons are derived from the Feather project:

airplay, alert-circle, alert-octagon, alert-triangle, aperture, arrow-down-circle, arrow-down-left, arrow-down-right, arrow-down, arrow-left-circle, arrow-left, arrow-right-circle, arrow-right, arrow-up-circle, arrow-up-left, arrow-up-right, arrow-up, at-sign, calendar, cast, check, chevron-down, chevron-left, chevron-right, chevron-up, chevrons-down, chevrons-left, chevrons-right, chevrons-up, circle, clipboard, clock, code, columns, command, compass, corner-down-left, corner-down-right, corner-left-down, corner-left-up, corner-right-down, corner-right-up, corner-up-left, corner-up-right, crosshair, database, divide-circle, divide-square, dollar-sign, download, external-link, feather, frown, hash, headphones, help-circle, info, italic, key, layout, life-buoy, link-2, link, loader, lock, log-in, log-out, maximize, meh, minimize, minimize-2, minus-circle, minus-square, minus, monitor, moon, more-horizontal, more-vertical, move, music, navigation-2, navigation, octagon, pause-circle, percent, plus-circle, plus-square, plus, power, radio, rss, search, server, share, shopping-bag, sidebar, smartphone, smile, square, table-2, tablet, target, terminal, trash-2, trash, triangle, tv, type, upload, x-circle, x-octagon, x-square, x, zoom-in, zoom-out

The MIT License (MIT) (for the icons listed above)

Copyright (c) 2013-present Cole Bemis

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
*/
{
 "calendar-days": "<path d='M8 2v4'/><path d='M16 2v4'/><rect width='18' height='18' x='3' y='4' rx='2'/><path d='M3 10h18'/><path d='M8 14h.01'/><path d='M12 14h.01'/><path d='M16 14h.01'/><path d='M8 18h.01'/><path d='M12 18h.01'/><path d='M16 18h.01'/>",
 "calendar-range": "<rect width='18' height='18' x='3' y='4' rx='2'/><path d='M16 2v4'/><path d='M3 10h18'/><path d='M8 2v4'/><path d='M17 14h-6'/><path d='M13 18H7'/><path d='M7 14h.01'/><path d='M17 18h.01'/>",
 "calendar-clock": "<path d='M16 14v2.2l1.6 1'/><path d='M16 2v4'/><path d='M21 7.5V6a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h3.5'/><path d='M3 10h5'/><path d='M8 2v4'/><circle cx='16' cy='16' r='6'/>",
 "clock-3": "<circle cx='12' cy='12' r='10'/><path d='M12 6v6h4'/>",
 "timer": "<line x1='10' x2='14' y1='2' y2='2'/><line x1='12' x2='15' y1='14' y2='11'/><circle cx='12' cy='14' r='8'/>",
 "check": "<path d='M20 6 9 17l-5-5'/>",
 "circle": "<circle cx='12' cy='12' r='10'/>",
 "circle-check": "<circle cx='12' cy='12' r='10'/><path d='m9 12 2 2 4-4'/>",
 "chevron-right": "<path d='m9 18 6-6-6-6'/>",
 "chevron-down": "<path d='m6 9 6 6 6-6'/>",
 "chevron-left": "<path d='m15 18-6-6 6-6'/>",
 "x": "<path d='M18 6 6 18'/><path d='m6 6 12 12'/>",
 "plus": "<path d='M5 12h14'/><path d='M12 5v14'/>",
 "arrow-right": "<path d='M5 12h14'/><path d='m12 5 7 7-7 7'/>",
 "arrow-up": "<path d='m5 12 7-7 7 7'/><path d='M12 19V5'/>",
 "arrow-up-right": "<path d='M7 7h10v10'/><path d='M7 17 17 7'/>",
 "rotate-ccw": "<path d='M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8'/><path d='M3 3v5h5'/>",
 "list": "<path d='M3 5h.01'/><path d='M3 12h.01'/><path d='M3 19h.01'/><path d='M8 5h13'/><path d='M8 12h13'/><path d='M8 19h13'/>",
 "list-checks": "<path d='M13 5h8'/><path d='M13 12h8'/><path d='M13 19h8'/><path d='m3 17 2 2 4-4'/><path d='m3 7 2 2 4-4'/>",
 "book-open": "<path d='M12 7v14'/><path d='M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z'/>",
 "book-open-text": "<path d='M12 7v14'/><path d='M16 12h2'/><path d='M16 8h2'/><path d='M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z'/><path d='M6 12h2'/><path d='M6 8h2'/>",
 "pen-line": "<path d='M13 21h8'/><path d='M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z'/>",
 "notebook-pen": "<path d='M13.4 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-7.4'/><path d='M2 6h4'/><path d='M2 10h4'/><path d='M2 14h4'/><path d='M2 18h4'/><path d='M21.378 5.626a1 1 0 1 0-3.004-3.004l-5.01 5.012a2 2 0 0 0-.506.854l-.837 2.87a.5.5 0 0 0 .62.62l2.87-.837a2 2 0 0 0 .854-.506z'/>",
 "pencil-line": "<path d='M13 21h8'/><path d='m15 5 4 4'/><path d='M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z'/>",
 "feather": "<path d='M12.67 19a2 2 0 0 0 1.416-.588l6.154-6.172a6 6 0 0 0-8.49-8.49L5.586 9.914A2 2 0 0 0 5 11.328V18a1 1 0 0 0 1 1z'/><path d='M16 8 2 22'/><path d='M17.5 15H9'/>",
 "send": "<path d='M14.536 21.686a.5.5 0 0 0 .937-.024l6.5-19a.496.496 0 0 0-.635-.635l-19 6.5a.5.5 0 0 0-.024.937l7.93 3.18a2 2 0 0 1 1.112 1.11z'/><path d='m21.854 2.147-10.94 10.939'/>",
 "play": "<path d='M5 5a2 2 0 0 1 3.008-1.728l11.997 6.998a2 2 0 0 1 .003 3.458l-12 7A2 2 0 0 1 5 19z'/>",
 "pause": "<rect x='14' y='3' width='5' height='18' rx='1'/><rect x='5' y='3' width='5' height='18' rx='1'/>",
 "square": "<rect width='18' height='18' x='3' y='3' rx='2'/>",
 "smile": "<circle cx='12' cy='12' r='10'/><path d='M8 14s1.5 2 4 2 4-2 4-2'/><line x1='9' x2='9.01' y1='9' y2='9'/><line x1='15' x2='15.01' y1='9' y2='9'/>",
 "coffee": "<path d='M10 2v2'/><path d='M14 2v2'/><path d='M16 8a1 1 0 0 1 1 1v8a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4V9a1 1 0 0 1 1-1h14a4 4 0 1 1 0 8h-1'/><path d='M6 2v2'/>",
 "mic": "<path d='M12 19v3'/><path d='M19 10v2a7 7 0 0 1-14 0v-2'/><rect x='9' y='2' width='6' height='13' rx='3'/>",
 "audio-lines": "<path d='M2 10v3'/><path d='M6 6v11'/><path d='M10 3v18'/><path d='M14 8v7'/><path d='M18 5v13'/><path d='M22 10v3'/>",
 "keyboard": "<path d='M10 8h.01'/><path d='M12 12h.01'/><path d='M14 8h.01'/><path d='M16 12h.01'/><path d='M18 8h.01'/><path d='M6 8h.01'/><path d='M7 16h10'/><path d='M8 12h.01'/><rect width='20' height='16' x='2' y='4' rx='2'/>",
 "sun": "<circle cx='12' cy='12' r='4'/><path d='M12 2v2'/><path d='M12 20v2'/><path d='m4.93 4.93 1.41 1.41'/><path d='m17.66 17.66 1.41 1.41'/><path d='M2 12h2'/><path d='M20 12h2'/><path d='m6.34 17.66-1.41 1.41'/><path d='m19.07 4.93-1.41 1.41'/>",
 "wind": "<path d='M12.8 19.6A2 2 0 1 0 14 16H2'/><path d='M17.5 8a2.5 2.5 0 1 1 2 4H2'/><path d='M9.8 4.4A2 2 0 1 1 11 8H2'/>",
 "footprints": "<path d='M4 16v-2.38C4 11.5 2.97 10.5 3 8c.03-2.72 1.49-6 4.5-6C9.37 2 10 3.8 10 5.5c0 3.11-2 5.66-2 8.68V16a2 2 0 1 1-4 0Z'/><path d='M20 20v-2.38c0-2.12 1.03-3.12 1-5.62-.03-2.72-1.49-6-4.5-6C14.63 6 14 7.8 14 9.5c0 3.11 2 5.66 2 8.68V20a2 2 0 1 0 4 0Z'/><path d='M16 17h4'/><path d='M4 13h4'/>",
 "video": "<path d='m16 13 5.223 3.482a.5.5 0 0 0 .777-.416V7.87a.5.5 0 0 0-.752-.432L16 10.5'/><rect x='2' y='6' width='14' height='12' rx='2'/>",
 "users": "<path d='M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2'/><path d='M16 3.128a4 4 0 0 1 0 7.744'/><path d='M22 21v-2a4 4 0 0 0-3-3.87'/><circle cx='9' cy='7' r='4'/>",
 "lock-keyhole": "<circle cx='12' cy='16' r='1'/><rect x='3' y='10' width='18' height='12' rx='2'/><path d='M7 10V7a5 5 0 0 1 10 0v3'/>",
 "shield-check": "<path d='M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z'/><path d='m9 12 2 2 4-4'/>",
 "inbox": "<polyline points='22 12 16 12 14 15 10 15 8 12 2 12'/><path d='M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z'/>",
 "sparkles": "<path d='M11.017 2.814a1 1 0 0 1 1.966 0l1.051 5.558a2 2 0 0 0 1.594 1.594l5.558 1.051a1 1 0 0 1 0 1.966l-5.558 1.051a2 2 0 0 0-1.594 1.594l-1.051 5.558a1 1 0 0 1-1.966 0l-1.051-5.558a2 2 0 0 0-1.594-1.594l-5.558-1.051a1 1 0 0 1 0-1.966l5.558-1.051a2 2 0 0 0 1.594-1.594z'/><path d='M20 2v4'/><path d='M22 4h-4'/><circle cx='4' cy='20' r='2'/>",
 "sliders-horizontal": "<path d='M10 5H3'/><path d='M12 19H3'/><path d='M14 3v4'/><path d='M16 17v4'/><path d='M21 12h-9'/><path d='M21 19h-5'/><path d='M21 5h-7'/><path d='M8 10v4'/><path d='M8 12H3'/>",
 "bell": "<path d='M10.268 21a2 2 0 0 0 3.464 0'/><path d='M3.262 15.326A1 1 0 0 0 4 17h16a1 1 0 0 0 .74-1.673C19.41 13.956 18 12.499 18 8A6 6 0 0 0 6 8c0 4.499-1.411 5.956-2.738 7.326'/>",
 "bell-off": "<path d='M10.268 21a2 2 0 0 0 3.464 0'/><path d='M17 17H4a1 1 0 0 1-.74-1.673C4.59 13.956 6 12.499 6 8a6 6 0 0 1 .258-1.742'/><path d='m2 2 20 20'/><path d='M8.668 3.01A6 6 0 0 1 18 8c0 2.687.77 4.653 1.707 6.05'/>",
 "message-circle": "<path d='M2.992 16.342a2 2 0 0 1 .094 1.167l-1.065 3.29a1 1 0 0 0 1.236 1.168l3.413-.998a2 2 0 0 1 1.099.092 10 10 0 1 0-4.777-4.719'/>",
 "undo-2": "<path d='M9 14 4 9l5-5'/><path d='M4 9h10.5a5.5 5.5 0 0 1 5.5 5.5a5.5 5.5 0 0 1-5.5 5.5H11'/>",
 "trash-2": "<path d='M10 11v6'/><path d='M14 11v6'/><path d='M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6'/><path d='M3 6h18'/><path d='M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2'/>",
 "minus": "<path d='M5 12h14'/>",
 "star": "<path d='M11.525 2.295a.53.53 0 0 1 .95 0l2.31 4.679a2.123 2.123 0 0 0 1.595 1.16l5.166.756a.53.53 0 0 1 .294.904l-3.736 3.638a2.123 2.123 0 0 0-.611 1.878l.882 5.14a.53.53 0 0 1-.771.56l-4.618-2.428a2.122 2.122 0 0 0-1.973 0L6.396 21.01a.53.53 0 0 1-.77-.56l.881-5.139a2.122 2.122 0 0 0-.611-1.879L2.16 9.795a.53.53 0 0 1 .294-.906l5.165-.755a2.122 2.122 0 0 0 1.597-1.16z'/>",
 "history": "<path d='M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8'/><path d='M3 3v5h5'/><path d='M12 7v5l4 2'/>",
 "leaf": "<path d='M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19 2c1 2 2 4.18 2 8 0 5.5-4.78 10-10 10Z'/><path d='M2 21c0-3 1.85-5.36 5.08-6C9.5 14.52 12 13 13 12'/>",
 "waves": "<path d='M2 6c.6.5 1.2 1 2.5 1C7 7 7 5 9.5 5c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1'/><path d='M2 12c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1'/><path d='M2 18c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1'/>",
 "alarm-clock": "<circle cx='12' cy='13' r='8'/><path d='M12 9v4l2 2'/><path d='M5 3 2 6'/><path d='m22 6-3-3'/><path d='M6.38 18.7 4 21'/><path d='M17.64 18.67 20 21'/>",
 "circle-plus": "<circle cx='12' cy='12' r='10'/><path d='M8 12h8'/><path d='M12 8v8'/>",
 "settings-2": "<path d='M14 17H5'/><path d='M19 7h-9'/><circle cx='17' cy='17' r='3'/><circle cx='7' cy='7' r='3'/>"
}
const I = (key,n=20,w=1.8) => `<svg class="ri" width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${icons[key] || ''}</svg>`
const wave = (n=24) => `<svg width="${n}" height="${n}" class="ri" viewBox="0 0 28 28" fill="none" stroke="currentColor" stroke-linecap="round" stroke-width="2.7" aria-hidden="true"><path d="M3 12v5m5.5-9v13m5.5-18v22m5.5-18v13m5.5-9v5"/></svg>`
const logo = (n=27) => `<svg width="${n}" height="${n}" viewBox="0 0 32 32" class="ri" aria-hidden="true"><g stroke="currentColor" stroke-width="4.6" stroke-linecap="round" transform="skewX(-13) translate(3.6 0)"><path d="M5 13v7m7-14v20m7-17v14m7-10v5"/></g></svg>`
const art = name => `<img class="art" alt="" src="art/${name}.svg">`
const esc = x => String(x).replace(/[&<>"']/g,s=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[s]))
const btn = (act,txt,cls='',label='') => `<button type="button" class="cursor-interaction ${cls}" data-do="${act}" ${label?`aria-label="${esc(label)}"`:''}>${txt}</button>`
const ib = (a,key,label,cls='',n=21,w=1.8) => btn(a,I(key,n,w),'round '+cls,label)
const arrow = I('chevron-right',17)
const pad = n => String(n).padStart(2,'0')
const clock = min => pad(Math.floor(min/60))+':'+pad(min%60)
const duration = t => `${t.len} 分钟`
const range = t => `${clock(t.start)} – ${clock(t.start+t.len)}`
const dow = ['一','二','三','四','五','六','日']
const names = ['潮汐','时序','留白','搭子','日笺']
const status = `<div class="rs-status" aria-hidden="true"><span>15:30</span><svg width="69" height="14" viewBox="0 0 69 14" fill="currentColor">
<rect y="8" width="3.1" height="4.5" rx=".9"/><rect x="4.5" y="6" width="3.1" height="6.5" rx=".9"/><rect x="9" y="3.5" width="3.1" height="9" rx=".9"/><rect x="13.5" y="1.1" width="3.1" height="11.4" rx=".9"/>
<path d="M22 4q8-7 16 0l-2 2q-6-5-12 0zm3 3q5-4.4 10 0l-2 2q-3-2.6-6 0zm3 3q2-2 4 0l-2 2.8z"/>
<rect x="43.5" y="1.4" width="22" height="11" rx="3.3" fill="none" stroke="currentColor" opacity=".55"/><rect x="45.1" y="3" width="18.8" height="7.8" rx="1.7"/><path d="M67 5q3 2 0 4z"/></svg></div>`
const initial = () => ({
  tasks:[
    {id:0, title:'产品经理面试', start:870, len:60, icon:'video', done:true, pin:true, info:'线上会议'},
    {id:1, title:'整理面试笔记', start:960, len:30, icon:'notebook-pen', info:'写下一个回答得好的问题'},
    {id:2, title:'产品周会', start:1020, len:45, icon:'users', pin:true, info:'会议室 A'},
    {id:3, title:'沿河慢跑', start:1110, len:40, icon:'footprints', info:'滨江步道'}
  ],
  backlog:['给小林回邮件','取快递'], notes:[], reply:'', remember:false, buffer:15, plan:null, snapshot:null,
  view:'', selected:17, diary:false, timer:'idle', seconds:0, end:null, quiet:false, draft:'', input:'', toast:''
})
function upcoming(s) { return s.tasks.filter(t=>!t.done && t.start>=930).sort((a,b)=>a.start-b.start) }
function dayStrip(s) {
  return `<div class="rs-week">${dow.map((d,i)=>btn('day:'+ (14+i),`<span>${d}</span><b>${14+i}</b>`,[s.selected===14+i?'picked':'',i===3?'today':''].join(' '),`12 月 ${14+i} 日 周${d}`)).join('')}</div>`
}
const iconNote = '<span class="rs-pin">'+I('lock-keyhole',13)+'</span>'
const ask = s=> !s.reply && !s.quiet
const agendaLink = (s,ct='全部日程') => btn('agenda',ct+arrow,'text-link')
const checkin = s=>s.quiet?'等你想聊时再说':s.reply==='later'?'稍后再聊面试':s.reply==='updated'?'接下来的安排已更新':'记下了，随时可以回看'
function tide(s){
 const next=upcoming(s)
 return `<div class="a-sky">${art('coast')}
 <div class="a-heading"><div><span>12 月 17 日　星期四</span><h1>下午好，Max</h1></div>
 ${ib('agenda','calendar-days','查看一周日程','a-calendar',21,1.75)}</div></div>
 <div class="a-paper">
 <div class="a-intro"><div class="a-brand">${logo(23)} Rhythm ${btn('privacy',I(s.quiet?'bell-off':'lock-keyhole',15),'a-secure','隐私与提醒')}</div>
 <h2>${ask(s)?'刚才的面试，聊得怎么样？':checkin(s)}</h2>
 <div class="a-replies">${ask(s)?
 btn('good','挺顺利的','a-chip')+btn('tired','有点累了','a-chip')+btn('later','晚点再说','a-link'):
 btn('recap','说说面试','a-chip')+btn('plan','调整日程','a-link')+(s.snapshot?btn('undo','撤销','a-link'):'')}</div></div>
 <div class="a-title"><h3>接下来</h3>${agendaLink(s,'查看全天')}</div>
 <div class="a-list">${next.slice(0,3).map(t=>`<div class="a-row">
 <span>${clock(t.start)}</span><i class="a-pin c${t.id}"></i>${btn('task:'+t.id,`<b>${esc(t.title)}</b>${t.pin?iconNote:''}<small>${duration(t)}</small>`,'a-job')}${ib('done:'+t.id,'circle','完成'+t.title,'a-tick',22,1.5)}</div>`).join('')||btn('capture','添加一件事 '+I('plus',18),'a-chip')}</div>
 <div class="a-nav">${btn('agenda',I('calendar-range',23)+'<span>日程</span>','a-nav-item active')}${btn('capture',wave(30),'a-mic','语音或文字添加')}${btn('memory',I('book-open',23)+'<span>记忆</span>','a-nav-item')}</div></div>`
}
function sequence(s){
 const list=s.tasks.filter(t=>t.id!==0).sort((a,b)=>a.start-b.start)
 const block = t=>`<div class="b-row ${t.done?'is-done':''}"><time>${clock(t.start)}</time>
 ${btn('task:'+t.id,`<div class="b-name">${I(t.icon,17,2)}<b>${esc(t.title)}</b>${t.done?I('check',16,2.4):t.pin?iconNote:''}</div>
 <span>${range(t)}${t.id===2?' · 会议室 A':''}</span>`,'b-block b'+t.id)}</div>`
 return `<header class="b-top">${btn('agenda','12 月'+I('chevron-down',19,2.4),'b-month')}
 <div>${ib('memory','book-open-text','回看记忆','b-book',22)}${ib('capture','plus','新建日程','b-add',24,2.1)}</div></header>
 ${dayStrip(s)}
 <div class="b-grid">${s.selected===17?
 `${block(s.tasks[0])}
 <div class="b-now"><strong>15:30</strong><i></i></div>
 <div class="b-ask">${ask(s)?
 `${btn('buffer',`${logo(18)}<b>面试刚结束，再歇 ${s.remember?s.buffer:15} 分钟？</b>${I('arrow-up-right',17,2)}`,'b-offer')}${ib('later','x','暂时忽略','b-skip',15)}`:
 btn(s.snapshot?'undo':'recap',`${logo(19)} ${checkin(s)} ${s.snapshot?' · 撤销':arrow}`,'b-offer')}</div>
 ${list.map(block).join('')}`:dayContent(s)}</div>
 <div class="b-bottom">${btn('inbox',`${I('inbox',20)} 待安排 <span>${s.backlog.length}</span>`,'b-inbox')}
 ${btn('capture',`${wave(21)} 说一句`,'b-talk')}</div>`
}
let ringMarkup
function ring(){
 if(ringMarkup)return ringMarkup
 let ribbons='',ticks=''
 const tau=2*Math.PI
 for(let i=0;i<62;i++){
   const t=i/61, p=[]
   for(let j=0;j<=200;j++){
     const a=tau*j/200
     const r=114+24*t+Math.sin(a*3+3.4*t)*12.5+Math.sin(a*2-5*t)*9+Math.cos(a*5+1.6*t)*4
     p.push([170+r*Math.cos(a),170+r*Math.sin(a)].map(v=>v.toFixed(1)).join(','))
   }
   ribbons+=`<path d="M${p.join('L')}Z" stroke-width="${i%9===0?.95:.56}" opacity="${(.55+.24*Math.cos(i*.5)).toFixed(2)}"/>`
 }
 for(let i=0;i<60;i++)ticks+=`<path d="M170 76v${i%5?2:5}" transform="rotate(${i*6} 170 170)" opacity="${i%5?.35:.88}"/>`
 ringMarkup=`<svg class="c-wave" viewBox="0 0 340 340" fill="none" aria-hidden="true"><defs><linearGradient id="rs-prism" x1=".1" x2=".82" y1=".22" y2=".95"><stop stop-color="#75f0ff"/><stop offset=".34" stop-color="#90ffce"/><stop offset=".68" stop-color="#5cddce"/><stop offset="1" stop-color="#6290ff"/></linearGradient></defs><g class="c-flow" stroke="url(#rs-prism)">${ribbons}</g><g stroke="#bafdef">${ticks}</g><circle cx="170" cy="76" r="2.7" fill="#baffdc"/></svg>`
 return ringMarkup
}
function secondsLabel(s) {
 const remain = s.timer==='active'?Math.max(0,Math.ceil((s.end-Date.now())/1000)):s.timer==='paused'?s.seconds:Math.max(0,((upcoming(s)[0]?.start??930)-930)*60)
 return pad(Math.floor(remain/60))+':'+pad(remain%60)
}
function pauseView(s){
 const next=upcoming(s)[0], playing=s.timer==='active', running=playing || s.timer==='paused'
 return `<header class="c-top">${btn('memory',logo(26)+'Rhythm','c-brand','Rhythm 记忆')}${btn('agenda','今日'+I('list',19),'c-menu')}</header>
  <div class="c-stage"><div class="c-copy">${ask(s)?'面试结束了，歇一会儿吧。':checkin(s)}</div>
    <div class="c-face ${playing?'breathing':''}">${ring()}
      <div class="c-center">${I('wind',23,1.65)}<strong class="c-time">${secondsLabel(s)}</strong><span>${running?playing?'休息中':'已暂停':next?'距离下一项':'今日已清空'}</span></div>
    </div>
    <div class="c-controls">${btn('timer',`${I(playing?'pause':'play',18,2)} ${playing?'暂停':running?'继续休息':'休息 5 分钟'}`,'c-start')}${running?ib('stop','square','结束休息','c-other',17):ib('plan','sliders-horizontal','调整接下来的时间','c-other',19)}</div>
    ${btn('recap',`${I('mic',18)} 说说刚才的面试`,'c-note')}
  </div>
  <div class="c-bottom">${next?btn('task:'+next.id,`<span class="c-next">${I(next.icon,21)}</span><span><small>下一项　${clock(next.start)}</small><b>${esc(next.title)}</b></span>${arrow}`,'c-up'):btn('agenda','回看今天'+arrow,'c-up')}${btn('capture',wave(24),'c-record','记录新日程')}</div>`
}
function companion(s){
 const next=upcoming(s)[0]
 return `<header class="d-top">${btn('memory','Rhythm<span>.</span>','d-word','Rhythm 记忆')}${ib('privacy',s.quiet?'bell-off':'settings-2','隐私与提醒','d-setting',21)}${ib('agenda','calendar-days','查看日程','d-cal',21)}</header>
  <div class="d-talk">
   <div class="d-dialog">${ask(s)?'面试结束啦！<br>聊得怎么样？':s.reply==='updated'?'都安排好啦！<br>就按你的节奏来。':s.reply==='noted'?'记下来了，<br>下次可以再看看。':'好呀，<br>想聊的时候叫我。'}</div>
   ${btn('recap',art('buddy'),'d-pal','和 Rhythm 聊聊')}
   <div class="d-answers">${ask(s)?
   btn('good',I('smile',18,2)+'超顺利','d-chip')+btn('tired',I('coffee',18,2)+'有点累','d-chip')+btn('later','晚点聊','d-later'):
   btn('recap','聊聊面试','d-chip')+btn('memory','翻翻记忆','d-chip')+(s.snapshot?btn('undo','撤销','d-later'):'')}</div>
  </div>
  <div class="d-footer">
  ${btn(next?'task:'+next.id:'agenda',`<span class="d-time"><small>接下来</small><b>${next?clock(next.start):'完成'}</b></span><span class="d-line"></span><span class="d-job"><b>${next?esc(next.title):'今天都完成了'}</b><small>${next?duration(next):'回看日程'}</small></span>${arrow}`,'d-ticket')}
  <div class="d-input">${btn('recap',wave(24)+'和我说说','d-speak')}${ib('write','keyboard','用键盘输入','d-type',22)}</div></div>`
}
function journal(s){
 const lines=s.tasks.slice().sort((a,b)=>a.start-b.start).map(t=>`<div class="e-entry ${t.done?'crossed':''}">${ib('done:'+t.id,t.done?'circle-check':'circle',t.done?'取消完成':'完成'+t.title,'e-check',17,1.45)}
 ${btn('task:'+t.id,`<time>${clock(t.start)}</time><b>${esc(t.title)}</b>${t.pin?iconNote:''}`,'e-event')}</div>`).join('')
 return `<header class="e-top">${btn('privacy',`Rhythm<span>日笺</span>`,'e-logo','日笺 · 隐私与提醒')}${ib('agenda','calendar-days','翻日历','e-cal',20,1.55)}</header>
   ${btn('agenda',`<span class="e-date"><strong>17</strong><small>十二月　星期四</small></span>${art('poppy')}`,'e-hero','12 月 17 日，查看日历')}
   <div class="e-tabs">${btn('journal:day','今日安排',s.diary?'':'selected')}${btn('journal:notes','我的随记',s.diary?'selected':'')}${ib('capture','plus','新建日程','e-add',20)}</div>
   <div class="e-lines">${s.diary?journalNotes(s):lines}</div>
   <div class="e-note"><span>${I('feather',19,1.6)} ${ask(s)?'面试里，哪句话让你印象最深？':'这一刻，想记点什么？'}</span>
    ${btn('jot','写下一句…'+I('pencil-line',17,1.6),'e-write')}</div>
   <div class="e-base">${btn('memory',I('book-open',19,1.5)+' 记忆','e-memo')}${btn('recap',wave(21)+' 语音随记','e-rec')}${btn('plan',I('calendar-clock',19,1.55)+' 排程','e-memo')}</div>`
}
function journalNotes(s){
 if(!s.notes.length&&!s.seed.length)return secondary('jot','写下第一条随记')
 return [...s.notes,...s.seed].map(n=>
 btn('memory',`<time>${n.when}</time><span>${esc(n.text)}</span>`,'e-n-item')).join('')
}
const submit = (a,text) => btn(a,text,'rs-primary')
const secondary = (a,text) => btn(a,text,'rs-sub')
const row = (a,icon,text,info='',tail=arrow) => btn(a,`${I(icon,21)}<span><b>${esc(text)}</b>${info?`<small>${esc(info)}</small>`:''}</span>${tail}`,'rs-row')
const local = `<div class="rs-private">${I('lock-keyhole',13)} 仅保留在本次演示中</div>`
const toggle = (a,icon,text,detail,on) => row(a,icon,text,detail,`<span class="rs-switch ${on?'on':''}" ><i></i></span>`).replace('<button ',`<button role="switch" aria-checked="${on}" `)
const both = (a,b) => `<div class="rs-actions">${a+b}</div>`
const freeTime = (s,start,len,id) => {
 const list=s.tasks.filter(t=>t.id!==id && !t.done).sort((a,b)=>a.start-b.start)
 let next=Math.max(930,start)
 for(const busy of list){
   if(busy.start<next+len && busy.start+busy.len>next) next=busy.start+busy.len+5
 }
 return next
}
function propose(s,t,delay=15,mode='shift') {
 const after={...t,start:freeTime(s,t.start+delay,t.len,t.id)}
 s.plan={before:t,after,delay,mode}
}
function shiftNext(s,delay,mode) {
 const t=upcoming(s).find(x=>!x.pin)
 if(!t)return false
 propose(s,t,delay,mode)
 return true
}
function addTask(s,txt,from=-1){
 let title=txt, start=960, len=30
 const exact=txt.match(/([01]?\d|2[0-3])[:：]([0-5]\d)/)
 if(exact){
  start=Math.max(930,Number(exact[1])*60+Number(exact[2]))
  title=txt.replace(exact[0],'').trim() || '新任务'
 }
 if(txt==='晚上八点读书半小时'){title='读书';start=1200}
 if(txt==='傍晚取快递，十分钟'){title='取快递';start=1080;len=10}
 if(txt==='给小林回邮件')len=15
 if(txt==='取快递')len=10
 const after={id:Math.max(...s.tasks.map(t=>t.id))+1,title,len,icon:'calendar-days',start:freeTime(s,start,len,-1),info:'自动安排'}
 if(after.start+len>1440)return false
 s.plan={mode:'add',after,from}
 return true
}
function dayContent(s){
 if(s.selected!==17)return `<div class="rs-empty">${I('calendar-days',32,1.4)}<h3>12 月 ${s.selected} 日</h3><p>这一天没有安排。</p>${secondary('day:17','回到今天')}</div>`
 return s.tasks.slice().sort((a,b)=>a.start-b.start).map(t=>row('task:'+t.id,t.done?'circle-check':t.icon,t.title,`${range(t)}${t.pin?'　固定':''}`,arrow)).join('')
}
function preview(s){
 const {after:t,before,mode,delay}=s.plan
 const add=mode==='add',early=mode==='early'
 const clash=before&&t.start!==before.start+delay
 const reason=add?'已经避开今天的其他日程，可以先看看这个时间。':clash?'这个时间和已有安排冲突，已帮你找到下一个空档。':early?
 '刚才的想法还很清晰，要趁现在把它整理下来吗？':mode==='rest'?
 `面试刚结束，先歇一会儿。把「${esc(t.title)}」往后挪 ${delay} 分钟。`:
 `「${esc(t.title)}」可以晚一点开始，时长保持不变。`
 const fixed=upcoming(s).filter(x=>x.pin)[0]
 return `<p class="rs-copy">${reason}</p>
  <div class="rs-preview"><span>${I(t.icon,19)}<b>${esc(t.title)}</b></span>
  ${before?`<del>${range(before)}</del>`:''}<strong>${before?I('arrow-right',21):''}${range(t)}</strong></div>
  ${!add&&!early?`<div class="rs-choices">${[15,30,60].map(m=>btn('delay:'+m,'推迟 '+m+' 分钟',delay===m?'chosen':'')).join('')}</div>`:''}
  ${fixed?`<div class="rs-fixed">${I('lock-keyhole',15)} ${clock(fixed.start)} ${esc(fixed.title)}保持不变</div>`:''}
  ${mode==='rest'?toggle('preference','history','下次也留出空档',`面试后多留 ${delay} 分钟休息`,s.keep):''}
  ${submit('apply',add?'加入今天的日程':'确认调整')}${secondary('cancel',add?'返回修改':'保留原安排')}`
}
function composer(s){
 const m=s.view, task=['write','capture'].includes(m),good=m==='good'
 const label=task?'今天想安排什么？':good?'是哪一点让你觉得顺利？':'刚才的面试，想记住什么？'
 const samples=task?['晚上八点读书半小时','傍晚取快递，十分钟']:['先讲结论，再举例，回答清楚多了。','面试官对我的小项目很感兴趣。']
 const speech= !['jot','write'].includes(m)
 return `${speech?`<div class="rs-voice">${wave(32)}<span>语音示例 · 点选一句即可体验</span></div>`:''}
 <label class="rs-label">${label}<textarea rows="3" maxlength="150" placeholder="${task?'输入任务，可带时间，如 20:00 读书':'写下一句也可以…'}">${esc(s.input)}</textarea></label>
 <div class="rs-examples">${samples.map((tx,i)=>btn('example:'+i,esc(tx))).join('')}</div>
 ${local}
 ${submit('submit',task?'预览安排':'保存随记')}${secondary(task?'recap':'write',task?'我想记录感受':'我想添加日程')}`
}
function memory(s){
 return `<p class="rs-copy">你主动留下的随记和排程偏好，随时可以删掉。</p>
 ${s.remember?row('forget','history',`面试后多留 ${s.buffer} 分钟`,'用于下一次安排面试后的任务',I('trash-2',17)):''}
 <h3>最近的随记</h3>${s.notes.map((n,i)=>`<div class="rs-memo"><small>今天 · ${n.when}　面试后</small><p>${esc(n.text)}</p>${ib('delete:'+i,'trash-2','删除随记','',17)}</div>`).join('')}
 ${s.seed.map((n,i)=>`<div class="rs-memo"><small>${n.when}</small><p>${n.text}</p>${ib('seed:'+i,'trash-2','删除随记','',17)}</div>`).join('')}
 ${!s.notes.length&&!s.seed.length?'<p class="rs-copy">还没有随记。</p>':''}
 ${row('privacy','shield-check','隐私与提醒','管理主动问候和记忆')}${submit('jot','写一条随记')}`
}
function panel(s){
 const t=s.tasks.find(v=>v.id===s.id)
 switch(s.view){
 case 'agenda': return ['12 月 · 本周',`${dayStrip(s)}<div class="rs-scroll">${dayContent(s)}</div>${s.selected===17?both(secondary('plan','调整日程'),submit('capture',I('plus',18)+' 添加任务')):''}${row('inbox','inbox','待安排',s.backlog.length+' 件')}`]
 case 'task':return [t.title,`<div class="rs-info">${I(t.icon,29)}<strong>${range(t)}</strong><p>今天 · ${duration(t)}　${t.pin?'时间固定':'灵活安排'}</p></div>
  <p class="rs-copy">${esc(t.info||'今天的安排')}</p>
  ${!t.done && !t.pin?row('shift','clock-3','晚一点开始','先预览新的时间'):''}
  ${t.pin?`<div class="rs-fixed">${I('lock-keyhole',16)} 自动排程不会移动这项安排</div>`:''}
  ${t.id===0?row('recap','feather','说说这次面试'):''}
  ${submit('done:'+t.id,t.done?'标为未完成':I('check',18)+' 标为完成')}${secondary('agenda','查看全天')}`]
 case 'plan':return [s.plan.mode==='add'?'新日程预览':'调整预览',preview(s)]
 case 'inbox':return ['今天 · 待安排',`<p class="rs-copy">${s.backlog.length?'选择一件事，看看今天何时有空。':'都安排好了，今天没有待排任务。'}</p>${s.backlog.map((t,i)=>row('pick:'+i,'inbox',t,'找个空档')).join('')}${submit('capture','添加任务')}`]
 case 'memory':return ['我的记忆',memory(s)]
 case 'privacy':return ['隐私与提醒',`<div class="rs-info">${I('shield-check',30)}<strong>由你决定记住什么</strong><p>此原型只在页面内演示。刷新后清空记录，不调用麦克风，也不读取真实日历。</p></div>
 ${toggle('quiet',s.quiet?'bell-off':'bell','今天先别问我','暂停今天的主动提问',s.quiet)}
 ${toggle('remember','history',`面试后多留 ${s.buffer} 分钟`,'允许排程使用这条偏好',s.remember)}
 ${row('memory','book-open','查看和删除随记')}${submit('close','完成')}`]
 case 'saved':return ['已记在随记里',`<div class="rs-info">${I('check',26)}<p>${esc(s.notes[0]?.text||'')}</p></div>
 ${upcoming(s).some(t=>t.id===1&&freeTime(s,t.start-15,t.len,t.id)<t.start)?row('early','notebook-pen','趁现在整理面试笔记','预览能提前到几点'):''}
 ${submit('close','回到今天')}${secondary('memory','查看我的记忆')}`]
 case 'capture':case 'write':case 'jot':case 'good':case 'recap':return [({capture:'说一句',write:'添加日程',jot:'写随记',good:'聊得很顺利',recap:'聊聊刚才'})[s.view],composer(s)]
 default:return ['','']
 }
}
const saved = window.openai?.widgetState?.privateContent
const models=[]
function preserve(){
 const preferences=models.map(({s})=>({quiet:s.quiet,remember:s.remember,buffer:s.buffer,diary:s.diary,selected:s.selected}))
 window.openai?.setWidgetState?.({privateContent:{preferences},modelContent:null})?.catch(()=>{})
}
function restore(s,v){
 if(!v)return
 for(const key of ['quiet','remember','diary'])if(typeof v[key]==='boolean')s[key]=v[key]
 if([15,30,60].includes(v.buffer))s.buffer=v.buffer
 if(Number.isInteger(v.selected)&&v.selected>=14&&v.selected<=20)s.selected=v.selected
}
window.addEventListener('openai:set_globals',event=>{
 const state=event.detail?.globals?.widgetState?.privateContent
 if(state?.preferences)models.forEach(({s,render},i)=>{if(!s.view){restore(s,state.preferences[i]);render()}})
})
function mount(el,i) {
 const s=initial()
 s.seed=[{text:'上午思路很清楚，先把提纲写完了。',when:'10:45'},{text:'下次试试先说结论，再讲过程。',when:'昨天'}]
 restore(s,saved?.preferences?.[i])
 const home=[tide,sequence,pauseView,companion,journal][i]
 const stack=[]
 let dismiss, focusReturn, ticker
 const redraw=()=>{
   el.querySelector('.rs-main').innerHTML=home(s)
 }
 const render=()=>{
   const old=el.querySelector('.rs-main')
   if(!old)el.innerHTML=status+'<div class="rs-main"></div><div class="rs-home"></div><div class="rs-popup"></div><div class="rs-toast" role="status" aria-live="polite"></div>'
   const main=el.querySelector('.rs-main'),popup=el.querySelector('.rs-popup')
   const keepScroll=main.querySelector('.b-grid,.e-lines')?.scrollTop||0
   redraw()
   const scroller=main.querySelector('.b-grid,.e-lines')
   if(scroller)scroller.scrollTop=keepScroll
   main.inert=Boolean(s.view)
   if(s.view){
    const [title,body]=panel(s)
    const previous=popup.querySelector('.rs-sheet')?.scrollTop||0
    popup.innerHTML=`<div class="rs-shade" data-do="close"></div><section class="rs-sheet" role="dialog" aria-modal="true" aria-label="${esc(title)}"><header>${stack.length?ib('back','chevron-left','返回','rs-close',19):''}<h2>${esc(title)}</h2>${ib('close','x','关闭','rs-close',19)}</header>${body}</section>`
    if(s.view===popup.dataset.last)popup.querySelector('.rs-sheet').scrollTop=previous
   }else popup.replaceChildren()
   popup.dataset.last=s.view
   if(s.view)popup.querySelector('button')?.focus({preventScroll:true})
 }
 const show=(name)=>{
  if(s.view!==name){
   if(stack.includes(name)){stack.length=stack.indexOf(name)}
   else if(s.view)stack.push(s.view)
   s.view=name
  }
 }
 const close=()=>{s.view='';s.input='';s.plan=null;stack.length=0}
 const back=()=>{if(stack.length)s.view=stack.pop();else close()}
 const note=(message,undo=false)=>{
   const toast=el.querySelector('.rs-toast')
   clearTimeout(dismiss)
   toast.innerHTML=`<div>${message}${undo?btn('undo','撤销'):''}</div>`
   dismiss=setTimeout(()=>toast.replaceChildren(),4200)
 }
 function rememberUndo(){
   s.snapshot={tasks:s.tasks.map(t=>({...t})),backlog:s.backlog.slice(),reply:s.reply,remember:s.remember,buffer:s.buffer,notes:s.notes.slice(),seed:s.seed.slice()}
 }
 function planNext(mode){
   s.keep=s.remember
   if(shiftNext(s,s.remember?s.buffer:15,mode))show('plan')
   else note('今天没有可移动的日程')
 }
 function tick(){
   if(s.end<=Date.now()){
     clearInterval(ticker)
     s.timer='idle';render();note('休息结束，慢慢回来')
   }else{
     const display=el.querySelector('.c-time')
     if(display)display.textContent=secondsLabel(s)
   }
 }
 function handle(action){
   const [op,arg]=action.split(':'),id=Number(arg)
   const previousView=s.view
   let message,undo=false
   switch(op){
    case 'close': close();break
    case 'back':case 'cancel':back();break
    case 'agenda':s.selected=17;stack.length=0;s.view='agenda';break
    case 'day':s.selected=id;break
    case 'task':s.id=id;show('task');break
    case 'journal':s.diary=arg==='notes';break
    case 'later':s.snapshot=null;s.reply='later';message='先不打扰你了';break
    case 'quiet':s.quiet=!s.quiet;break
    case 'remember':s.snapshot=null;s.remember=!s.remember;break
    case 'forget':s.snapshot=null;s.remember=false;message='已移除这条偏好';break
    case 'preference':s.keep=!s.keep;break
    case 'memory':case 'privacy':case 'inbox':show(op);break
    case 'good':case 'capture':case 'recap':case 'write':case 'jot':s.input='';show(op);break
    case 'example':{
     const txt=el.querySelectorAll('.rs-examples button')[id].textContent
     s.input=txt
     const area=el.querySelector('textarea')
     area.value=txt;area.focus({preventScroll:true});return
    }
    case 'submit':{
     const input=el.querySelector('textarea')
     s.input=input.value.trim()
     if(!s.input){input.focus({preventScroll:true});note('先写一句，或选一条示例');return}
     if(['write','capture'].includes(s.view)){
       if(addTask(s,s.input))show('plan')
       else{note('今晚没有这么长的空档，换个时间吧');return}
     }else{
       s.notes.unshift({text:s.input,when:'15:30'});s.input='';s.reply='noted'
       s.diary=true;s.snapshot=null;stack.length=0;s.view='saved'
     }
     break
    }
    case 'delete':case 'seed':rememberUndo();s[op==='delete'?'notes':'seed'].splice(id,1);message='已删除这条随记';undo=true;break
    case 'pick':if(addTask(s,s.backlog[id],id))show('plan');else note('今天没有足够的空档');break
    case 'buffer':case 'tired':planNext('rest');break
    case 'plan':planNext('shift');break
    case 'early':{
     const t=s.tasks.find(x=>x.id===1)
     if(t&&!t.done&&!t.pin){propose(s,t,-15,'early');show('plan')}
     break
    }
    case 'shift':{
      const t=s.tasks.find(x=>x.id===s.id)
      if(!t.pin){propose(s,t);show('plan')}
      break
    }
    case 'delay':propose(s,s.plan.before,id,s.plan.mode);break
    case 'apply':{
      const p=s.plan
      if(!p||p.before?.pin)return
      if(p.after.start+p.after.len>1440){note('今晚没有这么长的空档');return}
      rememberUndo()
      if(p.mode==='add'){
       s.tasks.push(p.after)
       if(p.from>=0)s.backlog.splice(p.from,1)
      }else s.tasks=s.tasks.map(t=>t.id===p.after.id?p.after:t)
      if(p.mode==='rest'){s.remember=s.keep;if(s.keep)s.buffer=p.delay}
      s.reply='updated';s.diary=false;s.selected=17
      message=`已${p.mode==='add'?'安排在':'调整至'} ${clock(p.after.start)}`;undo=true;close()
      break
    }
    case 'undo':{
      if(!s.snapshot)return
      Object.assign(s,s.snapshot);s.snapshot=null;close();message='已撤销'
      break
    }
    case 'done':{
      rememberUndo();const task=s.tasks.find(t=>t.id===id)
      task.done=!task.done
      message=task.done?'已标为完成':'已恢复到日程';undo=true
      if(s.view==='task')back()
      break
    }
    case 'timer':
      if(s.timer==='active'){
       s.seconds=Math.max(0,Math.ceil((s.end-Date.now())/1000));s.timer='paused';clearInterval(ticker)
      }else {
       s.end=Date.now()+(s.timer==='paused'?s.seconds:300)*1000
       s.timer='active';ticker=setInterval(tick,300)
      }
      break
    case 'stop':s.timer='idle';clearInterval(ticker);message='休息结束';break
    default:return
   }
   render()
   if(!s.view&&previousView&&focusReturn)el.querySelector(`[data-do="${focusReturn}"]`)?.focus({preventScroll:true})
   if(!s.view&&(op==='journal'||op==='day'))el.querySelector('.e-lines,.b-grid').scrollTop=0
   if(message)note(message,undo)
   else el.querySelector('.rs-toast').replaceChildren()
   preserve()
 }
 el.addEventListener('input',e=>{if(e.target.matches('textarea'))s.input=e.target.value})
 el.addEventListener('click',e=>{
   const target=e.target.closest('[data-do]')
   if(!target)return
   if(!s.view)focusReturn=target.dataset.do
   handle(target.dataset.do)
 })
 el.addEventListener('keydown',e=>{
   if(e.key==='Escape'&&s.view){e.preventDefault();handle('back')}
   if(e.key==='Enter'&&e.target.matches('textarea')&&!e.isComposing&&!e.shiftKey){e.preventDefault();handle('submit')}
 })
 render()
 models.push({s,render})
 if(globalThis.Tweak){
   const theme={round:[26,17,26,32,11][i],color:['#2468dd','#191b20','#a4f6dc','#211c30','#b23b24'][i]}
   const tweak=new Tweak({container:el,onChange:()=>{
    el.style.setProperty('--accent',theme.color)
    el.style.setProperty('--round',theme.round+'px')
   }})
   tweak.addColorPicker(theme,'color',{label:'强调色',reference:'--accent'})
   tweak.addSlider(theme,'round',{label:'面板圆角',min:4,max:36,unit:'px',reference:'--round'})
 }
}
root.querySelectorAll('.device').forEach((el,i)=>mount(el,i))
})()
