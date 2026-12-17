/* ISC License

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
const rcIcons = {
 "smartphone": "<rect width='14' height='20' x='5' y='2' rx='2' ry='2'/><path d='M12 18h.01'/>",
 "search": "<path d='m21 21-4.34-4.34'/><circle cx='11' cy='11' r='8'/>",
 "calendar-days": "<path d='M8 2v4'/><path d='M16 2v4'/><rect width='18' height='18' x='3' y='4' rx='2'/><path d='M3 10h18'/><path d='M8 14h.01'/><path d='M12 14h.01'/><path d='M16 14h.01'/><path d='M8 18h.01'/><path d='M12 18h.01'/><path d='M16 18h.01'/>",
 "calendar": "<path d='M8 2v4'/><path d='M16 2v4'/><rect width='18' height='18' x='3' y='4' rx='2'/><path d='M3 10h18'/>",
 "columns-3": "<rect width='18' height='18' x='3' y='3' rx='2'/><path d='M9 3v18'/><path d='M15 3v18'/>",
 "clock-3": "<circle cx='12' cy='12' r='10'/><path d='M12 6v6h4'/>",
 "check": "<path d='M20 6 9 17l-5-5'/>",
 "chevron-right": "<path d='m9 18 6-6-6-6'/>",
 "chevron-down": "<path d='m6 9 6 6 6-6'/>",
 "chevron-left": "<path d='m15 18-6-6 6-6'/>",
 "x": "<path d='M18 6 6 18'/><path d='m6 6 12 12'/>",
 "plus": "<path d='M5 12h14'/><path d='M12 5v14'/>",
 "arrow-right": "<path d='M5 12h14'/><path d='m12 5 7 7-7 7'/>",
 "rotate-ccw": "<path d='M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8'/><path d='M3 3v5h5'/>",
 "list": "<path d='M3 5h.01'/><path d='M3 12h.01'/><path d='M3 19h.01'/><path d='M8 5h13'/><path d='M8 12h13'/><path d='M8 19h13'/>",
 "pen-line": "<path d='M13 21h8'/><path d='M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z'/>",
 "heart": "<path d='M2 9.5a5.5 5.5 0 0 1 9.591-3.676.56.56 0 0 0 .818 0A5.49 5.49 0 0 1 22 9.5c0 2.29-1.5 4-3 5.5l-5.492 5.313a2 2 0 0 1-3 .019L5 15c-1.5-1.5-3-3.2-3-5.5'/>",
 "keyboard": "<path d='M10 8h.01'/><path d='M12 12h.01'/><path d='M14 8h.01'/><path d='M16 12h.01'/><path d='M18 8h.01'/><path d='M6 8h.01'/><path d='M7 16h10'/><path d='M8 12h.01'/><rect width='20' height='16' x='2' y='4' rx='2'/>",
 "sun": "<circle cx='12' cy='12' r='4'/><path d='M12 2v2'/><path d='M12 20v2'/><path d='m4.93 4.93 1.41 1.41'/><path d='m17.66 17.66 1.41 1.41'/><path d='M2 12h2'/><path d='M20 12h2'/><path d='m6.34 17.66-1.41 1.41'/><path d='m19.07 4.93-1.41 1.41'/>",
 "map-pin": "<path d='M20 10c0 4.993-5.539 10.193-7.399 11.799a1 1 0 0 1-1.202 0C9.539 20.193 4 14.993 4 10a8 8 0 0 1 16 0'/><circle cx='12' cy='10' r='3'/>",
 "inbox": "<polyline points='22 12 16 12 14 15 10 15 8 12 2 12'/><path d='M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z'/>",
 "sliders-horizontal": "<path d='M10 5H3'/><path d='M12 19H3'/><path d='M14 3v4'/><path d='M16 17v4'/><path d='M21 12h-9'/><path d='M21 19h-5'/><path d='M21 5h-7'/><path d='M8 10v4'/><path d='M8 12H3'/>",
 "menu": "<path d='M4 5h16'/><path d='M4 12h16'/><path d='M4 19h16'/>",
 "ellipsis": "<circle cx='12' cy='12' r='1'/><circle cx='19' cy='12' r='1'/><circle cx='5' cy='12' r='1'/>",
 "trash-2": "<path d='M10 11v6'/><path d='M14 11v6'/><path d='M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6'/><path d='M3 6h18'/><path d='M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2'/>",
 "layers": "<path d='M12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83z'/><path d='M2 12a1 1 0 0 0 .58.91l8.6 3.91a2 2 0 0 0 1.65 0l8.58-3.9A1 1 0 0 0 22 12'/><path d='M2 17a1 1 0 0 0 .58.91l8.6 3.91a2 2 0 0 0 1.65 0l8.58-3.9A1 1 0 0 0 22 17'/>",
 "expand": "<path d='m15 15 6 6'/><path d='m15 9 6-6'/><path d='M21 16v5h-5'/><path d='M21 8V3h-5'/><path d='M3 16v5h5'/><path d='m3 21 6-6'/><path d='M3 8V3h5'/><path d='M9 9 3 3'/>",
 "circle-plus": "<circle cx='12' cy='12' r='10'/><path d='M8 12h8'/><path d='M12 8v8'/>",
}
const rcI = (key,n=20,w=1.8) => `<svg class="rc-i" width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${rcIcons[key] || ''}</svg>`
const rcLogo = (n=27) => `<svg width="${n}" height="${n}" viewBox="0 0 32 32" class="rc-i" aria-hidden="true"><g stroke="currentColor" stroke-width="4.6" stroke-linecap="round" transform="skewX(-13) translate(3.6 0)"><path d="M5 13v7m7-14v20m7-17v14m7-10v5"/></g></svg>`
const rcStatus = `<div class="rc-status" aria-hidden="true"><span>15:30</span><svg width="69" height="14" viewBox="0 0 69 14" fill="currentColor">
<rect y="8" width="3.1" height="4.5" rx=".9"/><rect x="4.5" y="6" width="3.1" height="6.5" rx=".9"/><rect x="9" y="3.5" width="3.1" height="9" rx=".9"/><rect x="13.5" y="1.1" width="3.1" height="11.4" rx=".9"/>
<path d="M22 4q8-7 16 0l-2 2q-6-5-12 0zm3 3q5-4.4 10 0l-2 2q-3-2.6-6 0zm3 3q2-2 4 0l-2 2.8z"/>
<rect x="43.5" y="1.4" width="22" height="11" rx="3.3" fill="none" stroke="currentColor" opacity=".55"/><rect x="45.1" y="3" width="18.8" height="7.8" rx="1.7"/><path d="M67 5q3 2 0 4z"/></svg></div>`
const rcBuddy = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 192 168" fill="none">
  <ellipse cx="94" cy="157" rx="47" ry="5.2" fill="#C7B8F4"/>
  <g fill="#171423">
    <g stroke="#171423" stroke-width="5.1" stroke-linecap="round" stroke-linejoin="round">
      <path d="M67 111Q58 134 36 131M110 111Q112 127 123 139M136 80Q163 85 169 59M43 67Q23 63 17 81" fill="none"/>
    </g>
    <path d="M17.4 76.8c6 1.2 7.4 7.7 5.2 10.2-1.1 1.3-2.7 1.3-4 .7.6 5.1-4 6.1-5.6 2.5-2 3.9-6 1.7-5.3-2.5C8.4 82.8 11.1 75.5 17.4 76.8Z"/>
    <path d="M166 62c-5-2.7-11.1-9.2-8.5-12.3 1.2-1.5 3.1-1.4 6.4 1.8-2.9-6.7-3.9-12.1-.4-12.5 2.6-.3 3.3 2.5 5.6 8.7 1.3-5.6 1.1-11.8 5.5-11.1 3.3.6 1.4 8.5.9 12.5 4.2-5.3 6.1-7 8-5.4 2.7 2.4-2.8 9.4-4.8 12.3-3.2 4.7-7.2 8.9-12.7 6Z"/>
    <path d="M44.8 126c-1.2 5-5.6 13.1-9.3 14.6-4.4 1.7-17.7-13.4-17-21.1.7-6.9 10.4-7.9 15.3-3.5 3.8 3.3 4.5 6.8 5.3 9.5 2.5-.4 4.3-1.1 5.7.5Z"/>
    <path d="M115.7 133c2.9-3.1 6.2-4.9 9.3-5.8 1.4 0 2.4 1.5 3.1 2.6 4.5-4.3 10.7-6.5 15.6-3.9 4.4 2.4 5.8 7 4.1 9.7-2.5 3.9-20.2 11.3-24.2 10.6-2.6-.5-8.9-11.5-7.9-13.2Z"/>
  </g>
  <path d="M24.1 117.7q3.4-1.5 6.5 1.4m104 10.7q4-2.2 6.9-.4" stroke="#F6F1FF" stroke-width="2.1" stroke-linecap="round"/>
  <path fill="#FF5435" d="M28 74Q23 67 34 57C29 54 35 46 44 42Q37 36 55 31Q48 25 69 23Q66 17 81 18C80 11 92 14 98 15Q105 8 113 20C118 15 125 24 126 28Q134 24 138 41C145 36 147 50 146 56Q155 56 149 73Q157 76 146 90C153 92 146 100 138 104Q143 110 126 114C129 121 118 122 110 121Q108 130 94 125C90 132 80 129 76 125Q68 132 59 120C52 124 47 115 46 110Q39 114 36 100C28 102 29 92 30 87Q21 87 28 74Z"/>
  <g fill="#DB341D">
    <path d="M46 55q4-9 9-8.9Q52 52 46 55Zm-1 5q5-5.6 8-4.6-.1 2.5-8 4.6Zm14-23q6-6 11-4.4-.9 3.5-11 4.4Z"/>
    <path d="M50 100q7 2.6 7.6 7-5.2-1.6-7.6-7Zm7-2Q64 101 64 105Q59 103 57 98Zm69.1-5.8Q127 86 131 85q0 5-4.9 7.2Z"/>
  </g>
  <g transform="rotate(-12 97 65)">
    <g fill="#FFFCF6">
      <ellipse cx="81.8" cy="59.5" rx="17.9" ry="21.7"/>
      <ellipse cx="117.8" cy="59.6" rx="16.8" ry="20.8"/>
    </g>
    <g fill="#171423">
      <ellipse cx="88.8" cy="55.6" rx="8.6" ry="11.6"/>
      <ellipse cx="125" cy="56" rx="7.9" ry="11.2"/>
    </g>
    <path d="M93 85.5c2.9 6.7 12.9 7.1 16.1.2" stroke="#171423" stroke-width="3.5" stroke-linecap="round"/>
    <path d="m66 81-4 3m10-2-3 3m60-5-3.1 3m9.9-4.4-3.6 3.4" stroke="#FFAE7B" stroke-width="2.8" stroke-linecap="round"/>
  </g>
  <g stroke="#171423" stroke-linecap="round" stroke-width="2.8">
    <path d="M18 50q4-8 11-11m-4 14q3-5 7-6m126-14q-3.7-3-4.5-8m10 4Q161 24 162 18M26 144l-6 4m12-2-3 6"/>
  </g>
  <path d="M31.5 7Q32.8 18.3 43 19.3 32.8 21.5 31 32 29.4 21.5 19 20q10.9-2.7 12.5-13Zm133 82.5Q166 102 177.5 103q-11 2.7-12.8 14-1.5-11.6-13.6-13.3 11.8-2 13.4-14.2Z" fill="#FFFDF8"/>
</svg>`
