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
const icons = {
 "file-text": "<path d='M6 22a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h8a2.4 2.4 0 0 1 1.704.706l3.588 3.588A2.4 2.4 0 0 1 20 8v12a2 2 0 0 1-2 2z'/><path d='M14 2v5a1 1 0 0 0 1 1h5'/><path d='M10 9H8'/><path d='M16 13H8'/><path d='M16 17H8'/>",
 "text-cursor-input": "<path d='M12 20h-1a2 2 0 0 1-2-2 2 2 0 0 1-2 2H6'/><path d='M13 8h7a2 2 0 0 1 2 2v4a2 2 0 0 1-2 2h-7'/><path d='M5 16H4a2 2 0 0 1-2-2v-4a2 2 0 0 1 2-2h1'/><path d='M6 4h1a2 2 0 0 1 2 2 2 2 0 0 1 2-2h1'/><path d='M9 6v12'/>",
 "smartphone": "<rect width='14' height='20' x='5' y='2' rx='2' ry='2'/><path d='M12 18h.01'/>",
 "download": "<path d='M12 15V3'/><path d='M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4'/><path d='m7 10 5 5 5-5'/>",
 "copy": "<rect width='14' height='14' x='8' y='8' rx='2' ry='2'/><path d='M4 16c-1.1 0-2-.9-2-2V4c0-1.1.9-2 2-2h10c1.1 0 2 .9 2 2'/>",
 "layout-grid": "<rect width='7' height='7' x='3' y='3' rx='1'/><rect width='7' height='7' x='14' y='3' rx='1'/><rect width='7' height='7' x='14' y='14' rx='1'/><rect width='7' height='7' x='3' y='14' rx='1'/>",
 "panel-left-close": "<rect width='18' height='18' x='3' y='3' rx='2'/><path d='M9 3v18'/><path d='m16 15-3-3 3-3'/>",
 "panel-left": "<rect width='18' height='18' x='3' y='3' rx='2'/><path d='M9 3v18'/>",
 "arrow-down-left": "<path d='M17 7 7 17'/><path d='M17 17H7V7'/>",
 "shield-off": "<path d='m2 2 20 20'/><path d='M5 5a1 1 0 0 0-1 1v7c0 5 3.5 7.5 7.67 8.94a1 1 0 0 0 .67.01c2.35-.82 4.48-1.97 5.9-3.71'/><path d='M9.309 3.652A12.252 12.252 0 0 0 11.24 2.28a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1v7a9.784 9.784 0 0 1-.08 1.264'/>",
 "hourglass": "<path d='M5 22h14'/><path d='M5 2h14'/><path d='M17 22v-4.172a2 2 0 0 0-.586-1.414L12 12l-4.414 4.414A2 2 0 0 0 7 17.828V22'/><path d='M7 2v4.172a2 2 0 0 0 .586 1.414L12 12l4.414-4.414A2 2 0 0 0 17 6.172V2'/>",
 "loader": "<path d='M12 2v4'/><path d='m16.2 7.8 2.9-2.9'/><path d='M18 12h4'/><path d='m16.2 16.2 2.9 2.9'/><path d='M12 18v4'/><path d='m4.9 19.1 2.9-2.9'/><path d='M2 12h4'/><path d='m4.9 4.9 2.9 2.9'/>",
 "circle-user-round": "<path d='M17.925 20.056a6 6 0 0 0-11.851.001'/><circle cx='12' cy='11' r='4'/><circle cx='12' cy='12' r='10'/>",
 "chevrons-up-down": "<path d='m7 15 5 5 5-5'/><path d='m7 9 5-5 5 5'/>",
 "flag": "<path d='M4 22V4a1 1 0 0 1 .4-.8A6 6 0 0 1 8 2c3 0 5 2 7.333 2q2 0 3.067-.8A1 1 0 0 1 20 4v10a1 1 0 0 1-.4.8A6 6 0 0 1 16 16c-3 0-5-2-8-2a6 6 0 0 0-4 1.528'/>",
 "tag": "<path d='M12.586 2.586A2 2 0 0 0 11.172 2H4a2 2 0 0 0-2 2v7.172a2 2 0 0 0 .586 1.414l8.704 8.704a2.426 2.426 0 0 0 3.42 0l6.58-6.58a2.426 2.426 0 0 0 0-3.42z'/><circle cx='7.5' cy='7.5' r='.5' fill='currentColor'/>",
 "repeat-2": "<path d='m2 9 3-3 3 3'/><path d='M13 18H7a2 2 0 0 1-2-2V6'/><path d='m22 15-3 3-3-3'/><path d='M11 6h6a2 2 0 0 1 2 2v10'/>",
 "sunset": "<path d='M12 10V2'/><path d='m4.93 10.93 1.41 1.41'/><path d='M2 18h2'/><path d='M20 18h2'/><path d='m19.07 10.93-1.41 1.41'/><path d='M22 22H2'/><path d='m16 6-4 4-4-4'/><path d='M16 18a4 4 0 0 0-8 0'/>",
 "sunrise": "<path d='M12 2v8'/><path d='m4.93 10.93 1.41 1.41'/><path d='M2 18h2'/><path d='M20 18h2'/><path d='m19.07 10.93-1.41 1.41'/><path d='M22 22H2'/><path d='m8 6 4-4 4 4'/><path d='M16 18a4 4 0 0 0-8 0'/>",
 "monitor-smartphone": "<path d='M18 8V6a2 2 0 0 0-2-2H4a2 2 0 0 0-2 2v7a2 2 0 0 0 2 2h8'/><path d='M10 19v-3.96 3.15'/><path d='M7 19h5'/><rect width='6' height='10' x='16' y='12' rx='2'/>",
 "cog": "<path d='M11 10.27 7 3.34'/><path d='m11 13.73-4 6.93'/><path d='M12 22v-2'/><path d='M12 2v2'/><path d='M14 12h8'/><path d='m17 20.66-1-1.73'/><path d='m17 3.34-1 1.73'/><path d='M2 12h2'/><path d='m20.66 17-1.73-1'/><path d='m20.66 7-1.73 1'/><path d='m3.34 17 1.73-1'/><path d='m3.34 7 1.73 1'/><circle cx='12' cy='12' r='2'/><circle cx='12' cy='12' r='8'/>",
 "circle-alert": "<circle cx='12' cy='12' r='10'/><line x1='12' x2='12' y1='8' y2='12'/><line x1='12' x2='12.01' y1='16' y2='16'/>",
 "volume-2": "<path d='M11 4.702a.705.705 0 0 0-1.203-.498L6.413 7.587A1.4 1.4 0 0 1 5.416 8H3a1 1 0 0 0-1 1v6a1 1 0 0 0 1 1h2.416a1.4 1.4 0 0 1 .997.413l3.383 3.384A.705.705 0 0 0 11 19.298z'/><path d='M16 9a5 5 0 0 1 0 6'/><path d='M19.364 18.364a9 9 0 0 0 0-12.728'/>",
 "save": "<path d='M15.2 3a2 2 0 0 1 1.4.6l3.8 3.8a2 2 0 0 1 .6 1.4V19a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z'/><path d='M17 21v-7a1 1 0 0 0-1-1H8a1 1 0 0 0-1 1v7'/><path d='M7 3v4a1 1 0 0 0 1 1h7'/>",
 "sliders-vertical": "<path d='M10 8h4'/><path d='M12 21v-9'/><path d='M12 8V3'/><path d='M17 16h4'/><path d='M19 12V3'/><path d='M19 21v-5'/><path d='M3 14h4'/><path d='M5 10V3'/><path d='M5 21v-7'/>",
 "calendar-plus": "<path d='M16 19h6'/><path d='M16 2v4'/><path d='M19 16v6'/><path d='M21 12.598V6a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h8.5'/><path d='M3 10h18'/><path d='M8 2v4'/>",
 "search": "<path d='m21 21-4.34-4.34'/><circle cx='11' cy='11' r='8'/>",
 "calendar-days": "<path d='M8 2v4'/><path d='M16 2v4'/><rect width='18' height='18' x='3' y='4' rx='2'/><path d='M3 10h18'/><path d='M8 14h.01'/><path d='M12 14h.01'/><path d='M16 14h.01'/><path d='M8 18h.01'/><path d='M12 18h.01'/><path d='M16 18h.01'/>",
 "calendar": "<path d='M8 2v4'/><path d='M16 2v4'/><rect width='18' height='18' x='3' y='4' rx='2'/><path d='M3 10h18'/>",
 "calendar-range": "<rect width='18' height='18' x='3' y='4' rx='2'/><path d='M16 2v4'/><path d='M3 10h18'/><path d='M8 2v4'/><path d='M17 14h-6'/><path d='M13 18H7'/><path d='M7 14h.01'/><path d='M17 18h.01'/>",
 "calendar-clock": "<path d='M16 14v2.2l1.6 1'/><path d='M16 2v4'/><path d='M21 7.5V6a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h3.5'/><path d='M3 10h5'/><path d='M8 2v4'/><circle cx='16' cy='16' r='6'/>",
 "calendar-check": "<path d='M8 2v4'/><path d='M16 2v4'/><rect width='18' height='18' x='3' y='4' rx='2'/><path d='M3 10h18'/><path d='m9 16 2 2 4-4'/>",
 "columns-3": "<rect width='18' height='18' x='3' y='3' rx='2'/><path d='M9 3v18'/><path d='M15 3v18'/>",
 "clock-3": "<circle cx='12' cy='12' r='10'/><path d='M12 6v6h4'/>",
 "timer": "<line x1='10' x2='14' y1='2' y2='2'/><line x1='12' x2='15' y1='14' y2='11'/><circle cx='12' cy='14' r='8'/>",
 "timer-reset": "<path d='M10 2h4'/><path d='M12 14v-4'/><path d='M4 13a8 8 0 0 1 8-7 8 8 0 1 1-5.3 14L4 17.6'/><path d='M9 17H4v5'/>",
 "check": "<path d='M20 6 9 17l-5-5'/>",
 "check-check": "<path d='M18 6 7 17l-5-5'/><path d='m22 10-7.5 7.5L13 16'/>",
 "circle": "<circle cx='12' cy='12' r='10'/>",
 "circle-check": "<circle cx='12' cy='12' r='10'/><path d='m9 12 2 2 4-4'/>",
 "chevron-right": "<path d='m9 18 6-6-6-6'/>",
 "chevron-down": "<path d='m6 9 6 6 6-6'/>",
 "chevron-left": "<path d='m15 18-6-6 6-6'/>",
 "x": "<path d='M18 6 6 18'/><path d='m6 6 12 12'/>",
 "plus": "<path d='M5 12h14'/><path d='M12 5v14'/>",
 "arrow-right": "<path d='M5 12h14'/><path d='m12 5 7 7-7 7'/>",
 "arrow-up": "<path d='m5 12 7-7 7 7'/><path d='M12 19V5'/>",
 "arrow-left": "<path d='m12 19-7-7 7-7'/><path d='M19 12H5'/>",
 "arrow-up-right": "<path d='M7 7h10v10'/><path d='M7 17 17 7'/>",
 "arrow-down": "<path d='M12 5v14'/><path d='m19 12-7 7-7-7'/>",
 "rotate-ccw": "<path d='M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8'/><path d='M3 3v5h5'/>",
 "list": "<path d='M3 5h.01'/><path d='M3 12h.01'/><path d='M3 19h.01'/><path d='M8 5h13'/><path d='M8 12h13'/><path d='M8 19h13'/>",
 "list-checks": "<path d='M13 5h8'/><path d='M13 12h8'/><path d='M13 19h8'/><path d='m3 17 2 2 4-4'/><path d='m3 7 2 2 4-4'/>",
 "book-open": "<path d='M12 7v14'/><path d='M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z'/>",
 "book-open-text": "<path d='M12 7v14'/><path d='M16 12h2'/><path d='M16 8h2'/><path d='M3 18a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1h5a4 4 0 0 1 4 4 4 4 0 0 1 4-4h5a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1h-6a3 3 0 0 0-3 3 3 3 0 0 0-3-3z'/><path d='M6 12h2'/><path d='M6 8h2'/>",
 "book-marked": "<path d='M10 2v8l3-3 3 3V2'/><path d='M4 19.5v-15A2.5 2.5 0 0 1 6.5 2H19a1 1 0 0 1 1 1v18a1 1 0 0 1-1 1H6.5a1 1 0 0 1 0-5H20'/>",
 "pen-line": "<path d='M13 21h8'/><path d='M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z'/>",
 "notebook-pen": "<path d='M13.4 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2v-7.4'/><path d='M2 6h4'/><path d='M2 10h4'/><path d='M2 14h4'/><path d='M2 18h4'/><path d='M21.378 5.626a1 1 0 1 0-3.004-3.004l-5.01 5.012a2 2 0 0 0-.506.854l-.837 2.87a.5.5 0 0 0 .62.62l2.87-.837a2 2 0 0 0 .854-.506z'/>",
 "pencil-line": "<path d='M13 21h8'/><path d='m15 5 4 4'/><path d='M21.174 6.812a1 1 0 0 0-3.986-3.987L3.842 16.174a2 2 0 0 0-.5.83l-1.321 4.352a.5.5 0 0 0 .623.622l4.353-1.32a2 2 0 0 0 .83-.497z'/>",
 "notebook-text": "<path d='M2 6h4'/><path d='M2 10h4'/><path d='M2 14h4'/><path d='M2 18h4'/><rect width='16' height='20' x='4' y='2' rx='2'/><path d='M9.5 8h5'/><path d='M9.5 12H16'/><path d='M9.5 16H14'/>",
 "feather": "<path d='M12.67 19a2 2 0 0 0 1.416-.588l6.154-6.172a6 6 0 0 0-8.49-8.49L5.586 9.914A2 2 0 0 0 5 11.328V18a1 1 0 0 0 1 1z'/><path d='M16 8 2 22'/><path d='M17.5 15H9'/>",
 "send": "<path d='M14.536 21.686a.5.5 0 0 0 .937-.024l6.5-19a.496.496 0 0 0-.635-.635l-19 6.5a.5.5 0 0 0-.024.937l7.93 3.18a2 2 0 0 1 1.112 1.11z'/><path d='m21.854 2.147-10.94 10.939'/>",
 "play": "<path d='M5 5a2 2 0 0 1 3.008-1.728l11.997 6.998a2 2 0 0 1 .003 3.458l-12 7A2 2 0 0 1 5 19z'/>",
 "pause": "<rect x='14' y='3' width='5' height='18' rx='1'/><rect x='5' y='3' width='5' height='18' rx='1'/>",
 "square": "<rect width='18' height='18' x='3' y='3' rx='2'/>",
 "heart": "<path d='M2 9.5a5.5 5.5 0 0 1 9.591-3.676.56.56 0 0 0 .818 0A5.49 5.49 0 0 1 22 9.5c0 2.29-1.5 4-3 5.5l-5.492 5.313a2 2 0 0 1-3 .019L5 15c-1.5-1.5-3-3.2-3-5.5'/>",
 "bookmark": "<path d='M17 3a2 2 0 0 1 2 2v15a1 1 0 0 1-1.496.868l-4.512-2.578a2 2 0 0 0-1.984 0l-4.512 2.578A1 1 0 0 1 5 20V5a2 2 0 0 1 2-2z'/>",
 "smile": "<circle cx='12' cy='12' r='10'/><path d='M8 14s1.5 2 4 2 4-2 4-2'/><line x1='9' x2='9.01' y1='9' y2='9'/><line x1='15' x2='15.01' y1='9' y2='9'/>",
 "meh": "<circle cx='12' cy='12' r='10'/><line x1='8' x2='16' y1='15' y2='15'/><line x1='9' x2='9.01' y1='9' y2='9'/><line x1='15' x2='15.01' y1='9' y2='9'/>",
 "coffee": "<path d='M10 2v2'/><path d='M14 2v2'/><path d='M16 8a1 1 0 0 1 1 1v8a4 4 0 0 1-4 4H7a4 4 0 0 1-4-4V9a1 1 0 0 1 1-1h14a4 4 0 1 1 0 8h-1'/><path d='M6 2v2'/>",
 "mic": "<path d='M12 19v3'/><path d='M19 10v2a7 7 0 0 1-14 0v-2'/><rect x='9' y='2' width='6' height='13' rx='3'/>",
 "mic-off": "<path d='M12 19v3'/><path d='M15 9.34V5a3 3 0 0 0-5.68-1.33'/><path d='M16.95 16.95A7 7 0 0 1 5 12v-2'/><path d='M18.89 13.23A7 7 0 0 0 19 12v-2'/><path d='m2 2 20 20'/><path d='M9 9v3a3 3 0 0 0 5.12 2.12'/>",
 "audio-lines": "<path d='M2 10v3'/><path d='M6 6v11'/><path d='M10 3v18'/><path d='M14 8v7'/><path d='M18 5v13'/><path d='M22 10v3'/>",
 "keyboard": "<path d='M10 8h.01'/><path d='M12 12h.01'/><path d='M14 8h.01'/><path d='M16 12h.01'/><path d='M18 8h.01'/><path d='M6 8h.01'/><path d='M7 16h10'/><path d='M8 12h.01'/><rect width='20' height='16' x='2' y='4' rx='2'/>",
 "headphones": "<path d='M3 14h3a2 2 0 0 1 2 2v3a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a9 9 0 0 1 18 0v7a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3'/>",
 "sun": "<circle cx='12' cy='12' r='4'/><path d='M12 2v2'/><path d='M12 20v2'/><path d='m4.93 4.93 1.41 1.41'/><path d='m17.66 17.66 1.41 1.41'/><path d='M2 12h2'/><path d='M20 12h2'/><path d='m6.34 17.66-1.41 1.41'/><path d='m19.07 4.93-1.41 1.41'/>",
 "moon": "<path d='M20.985 12.486a9 9 0 1 1-9.473-9.472c.405-.022.617.46.402.803a6 6 0 0 0 8.268 8.268c.344-.215.825-.004.803.401'/>",
 "cloud": "<path d='M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z'/>",
 "cloud-sun": "<path d='M12 2v2'/><path d='m4.93 4.93 1.41 1.41'/><path d='M20 12h2'/><path d='m19.07 4.93-1.41 1.41'/><path d='M15.947 12.65a4 4 0 0 0-5.925-4.128'/><path d='M13 22H7a5 5 0 1 1 4.9-6H13a3 3 0 0 1 0 6Z'/>",
 "wind": "<path d='M12.8 19.6A2 2 0 1 0 14 16H2'/><path d='M17.5 8a2.5 2.5 0 1 1 2 4H2'/><path d='M9.8 4.4A2 2 0 1 1 11 8H2'/>",
 "footprints": "<path d='M4 16v-2.38C4 11.5 2.97 10.5 3 8c.03-2.72 1.49-6 4.5-6C9.37 2 10 3.8 10 5.5c0 3.11-2 5.66-2 8.68V16a2 2 0 1 1-4 0Z'/><path d='M20 20v-2.38c0-2.12 1.03-3.12 1-5.62-.03-2.72-1.49-6-4.5-6C14.63 6 14 7.8 14 9.5c0 3.11 2 5.66 2 8.68V20a2 2 0 1 0 4 0Z'/><path d='M16 17h4'/><path d='M4 13h4'/>",
 "dumbbell": "<path d='M17.596 12.768a2 2 0 1 0 2.829-2.829l-1.768-1.767a2 2 0 0 0 2.828-2.829l-2.828-2.828a2 2 0 0 0-2.829 2.828l-1.767-1.768a2 2 0 1 0-2.829 2.829z'/><path d='m2.5 21.5 1.4-1.4'/><path d='m20.1 3.9 1.4-1.4'/><path d='M5.343 21.485a2 2 0 1 0 2.829-2.828l1.767 1.768a2 2 0 1 0 2.829-2.829l-6.364-6.364a2 2 0 1 0-2.829 2.829l1.768 1.767a2 2 0 0 0-2.828 2.829z'/><path d='m9.6 14.4 4.8-4.8'/>",
 "video": "<path d='m16 13 5.223 3.482a.5.5 0 0 0 .777-.416V7.87a.5.5 0 0 0-.752-.432L16 10.5'/><rect x='2' y='6' width='14' height='12' rx='2'/>",
 "map-pin": "<path d='M20 10c0 4.993-5.539 10.193-7.399 11.799a1 1 0 0 1-1.202 0C9.539 20.193 4 14.993 4 10a8 8 0 0 1 16 0'/><circle cx='12' cy='10' r='3'/>",
 "users": "<path d='M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2'/><path d='M16 3.128a4 4 0 0 1 0 7.744'/><path d='M22 21v-2a4 4 0 0 0-3-3.87'/><circle cx='9' cy='7' r='4'/>",
 "lock-keyhole": "<circle cx='12' cy='16' r='1'/><rect x='3' y='10' width='18' height='12' rx='2'/><path d='M7 10V7a5 5 0 0 1 10 0v3'/>",
 "lock-keyhole-open": "<circle cx='12' cy='16' r='1'/><rect width='18' height='12' x='3' y='10' rx='2'/><path d='M7 10V7a5 5 0 0 1 9.33-2.5'/>",
 "shield-check": "<path d='M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z'/><path d='m9 12 2 2 4-4'/>",
 "shield": "<path d='M20 13c0 5-3.5 7.5-7.66 8.95a1 1 0 0 1-.67-.01C7.5 20.5 4 18 4 13V6a1 1 0 0 1 1-1c2 0 4.5-1.2 6.24-2.72a1.17 1.17 0 0 1 1.52 0C14.51 3.81 17 5 19 5a1 1 0 0 1 1 1z'/>",
 "inbox": "<polyline points='22 12 16 12 14 15 10 15 8 12 2 12'/><path d='M5.45 5.11 2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.45-6.89A2 2 0 0 0 16.76 4H7.24a2 2 0 0 0-1.79 1.11z'/>",
 "sparkles": "<path d='M11.017 2.814a1 1 0 0 1 1.966 0l1.051 5.558a2 2 0 0 0 1.594 1.594l5.558 1.051a1 1 0 0 1 0 1.966l-5.558 1.051a2 2 0 0 0-1.594 1.594l-1.051 5.558a1 1 0 0 1-1.966 0l-1.051-5.558a2 2 0 0 0-1.594-1.594l-5.558-1.051a1 1 0 0 1 0-1.966l5.558-1.051a2 2 0 0 0 1.594-1.594z'/><path d='M20 2v4'/><path d='M22 4h-4'/><circle cx='4' cy='20' r='2'/>",
 "wand-sparkles": "<path d='m21.64 3.64-1.28-1.28a1.21 1.21 0 0 0-1.72 0L2.36 18.64a1.21 1.21 0 0 0 0 1.72l1.28 1.28a1.2 1.2 0 0 0 1.72 0L21.64 5.36a1.2 1.2 0 0 0 0-1.72'/><path d='m14 7 3 3'/><path d='M5 6v4'/><path d='M19 14v4'/><path d='M10 2v2'/><path d='M7 8H3'/><path d='M21 16h-4'/><path d='M11 3H9'/>",
 "sliders-horizontal": "<path d='M10 5H3'/><path d='M12 19H3'/><path d='M14 3v4'/><path d='M16 17v4'/><path d='M21 12h-9'/><path d='M21 19h-5'/><path d='M21 5h-7'/><path d='M8 10v4'/><path d='M8 12H3'/>",
 "menu": "<path d='M4 5h16'/><path d='M4 12h16'/><path d='M4 19h16'/>",
 "ellipsis": "<circle cx='12' cy='12' r='1'/><circle cx='19' cy='12' r='1'/><circle cx='5' cy='12' r='1'/>",
 "bell": "<path d='M10.268 21a2 2 0 0 0 3.464 0'/><path d='M3.262 15.326A1 1 0 0 0 4 17h16a1 1 0 0 0 .74-1.673C19.41 13.956 18 12.499 18 8A6 6 0 0 0 6 8c0 4.499-1.411 5.956-2.738 7.326'/>",
 "bell-off": "<path d='M10.268 21a2 2 0 0 0 3.464 0'/><path d='M17 17H4a1 1 0 0 1-.74-1.673C4.59 13.956 6 12.499 6 8a6 6 0 0 1 .258-1.742'/><path d='m2 2 20 20'/><path d='M8.668 3.01A6 6 0 0 1 18 8c0 2.687.77 4.653 1.707 6.05'/>",
 "messages-square": "<path d='M16 10a2 2 0 0 1-2 2H6.828a2 2 0 0 0-1.414.586l-2.202 2.202A.71.71 0 0 1 2 14.286V4a2 2 0 0 1 2-2h10a2 2 0 0 1 2 2z'/><path d='M20 9a2 2 0 0 1 2 2v10.286a.71.71 0 0 1-1.212.502l-2.202-2.202A2 2 0 0 0 17.172 19H10a2 2 0 0 1-2-2v-1'/>",
 "message-circle": "<path d='M2.992 16.342a2 2 0 0 1 .094 1.167l-1.065 3.29a1 1 0 0 0 1.236 1.168l3.413-.998a2 2 0 0 1 1.099.092 10 10 0 1 0-4.777-4.719'/>",
 "message-circle-heart": "<path d='M2.992 16.342a2 2 0 0 1 .094 1.167l-1.065 3.29a1 1 0 0 0 1.236 1.168l3.413-.998a2 2 0 0 1 1.099.092 10 10 0 1 0-4.777-4.719'/><path d='M7.828 13.07A3 3 0 0 1 12 8.764a3 3 0 0 1 5.004 2.224 3 3 0 0 1-.832 2.083l-3.447 3.62a1 1 0 0 1-1.45-.001z'/>",
 "message-circle-plus": "<path d='M2.992 16.342a2 2 0 0 1 .094 1.167l-1.065 3.29a1 1 0 0 0 1.236 1.168l3.413-.998a2 2 0 0 1 1.099.092 10 10 0 1 0-4.777-4.719'/><path d='M8 12h8'/><path d='M12 8v8'/>",
 "corner-down-right": "<path d='m15 10 5 5-5 5'/><path d='M4 4v7a4 4 0 0 0 4 4h12'/>",
 "undo-2": "<path d='M9 14 4 9l5-5'/><path d='M4 9h10.5a5.5 5.5 0 0 1 5.5 5.5a5.5 5.5 0 0 1-5.5 5.5H11'/>",
 "trash-2": "<path d='M10 11v6'/><path d='M14 11v6'/><path d='M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6'/><path d='M3 6h18'/><path d='M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2'/>",
 "minus": "<path d='M5 12h14'/>",
 "star": "<path d='M11.525 2.295a.53.53 0 0 1 .95 0l2.31 4.679a2.123 2.123 0 0 0 1.595 1.16l5.166.756a.53.53 0 0 1 .294.904l-3.736 3.638a2.123 2.123 0 0 0-.611 1.878l.882 5.14a.53.53 0 0 1-.771.56l-4.618-2.428a2.122 2.122 0 0 0-1.973 0L6.396 21.01a.53.53 0 0 1-.77-.56l.881-5.139a2.122 2.122 0 0 0-.611-1.879L2.16 9.795a.53.53 0 0 1 .294-.906l5.165-.755a2.122 2.122 0 0 0 1.597-1.16z'/>",
 "folder-open": "<path d='m6 14 1.5-2.9A2 2 0 0 1 9.24 10H20a2 2 0 0 1 1.94 2.5l-1.54 6a2 2 0 0 1-1.95 1.5H4a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h3.9a2 2 0 0 1 1.69.9l.81 1.2a2 2 0 0 0 1.67.9H18a2 2 0 0 1 2 2v2'/>",
 "layers": "<path d='M12.83 2.18a2 2 0 0 0-1.66 0L2.6 6.08a1 1 0 0 0 0 1.83l8.58 3.91a2 2 0 0 0 1.66 0l8.58-3.9a1 1 0 0 0 0-1.83z'/><path d='M2 12a1 1 0 0 0 .58.91l8.6 3.91a2 2 0 0 0 1.65 0l8.58-3.9A1 1 0 0 0 22 12'/><path d='M2 17a1 1 0 0 0 .58.91l8.6 3.91a2 2 0 0 0 1.65 0l8.58-3.9A1 1 0 0 0 22 17'/>",
 "history": "<path d='M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8'/><path d='M3 3v5h5'/><path d='M12 7v5l4 2'/>",
 "brain": "<path d='M12 18V5'/><path d='M15 13a4.17 4.17 0 0 1-3-4 4.17 4.17 0 0 1-3 4'/><path d='M17.598 6.5A3 3 0 1 0 12 5a3 3 0 1 0-5.598 1.5'/><path d='M17.997 5.125a4 4 0 0 1 2.526 5.77'/><path d='M18 18a4 4 0 0 0 2-7.464'/><path d='M19.967 17.483A4 4 0 1 1 12 18a4 4 0 1 1-7.967-.517'/><path d='M6 18a4 4 0 0 1-2-7.464'/><path d='M6.003 5.125a4 4 0 0 0-2.526 5.77'/>",
 "circuit-board": "<rect width='18' height='18' x='3' y='3' rx='2'/><path d='M11 9h4a2 2 0 0 0 2-2V3'/><circle cx='9' cy='9' r='2'/><path d='M7 21v-4a2 2 0 0 1 2-2h4'/><circle cx='15' cy='15' r='2'/>",
 "expand": "<path d='m15 15 6 6'/><path d='m15 9 6-6'/><path d='M21 16v5h-5'/><path d='M21 8V3h-5'/><path d='M3 16v5h5'/><path d='m3 21 6-6'/><path d='M3 8V3h5'/><path d='M9 9 3 3'/>",
 "maximize-2": "<path d='M15 3h6v6'/><path d='m21 3-7 7'/><path d='m3 21 7-7'/><path d='M9 21H3v-6'/>",
 "minimize-2": "<path d='m14 10 7-7'/><path d='M20 10h-6V4'/><path d='m3 21 7-7'/><path d='M4 14h6v6'/>",
 "move-up-right": "<path d='M13 5H19V11'/><path d='M19 5L5 19'/>",
 "toggle-right": "<circle cx='15' cy='12' r='3'/><rect width='20' height='14' x='2' y='5' rx='7'/>",
 "leaf": "<path d='M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19 2c1 2 2 4.18 2 8 0 5.5-4.78 10-10 10Z'/><path d='M2 21c0-3 1.85-5.36 5.08-6C9.5 14.52 12 13 13 12'/>",
 "waves": "<path d='M2 6c.6.5 1.2 1 2.5 1C7 7 7 5 9.5 5c2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1'/><path d='M2 12c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1'/><path d='M2 18c.6.5 1.2 1 2.5 1 2.5 0 2.5-2 5-2 2.6 0 2.4 2 5 2 2.5 0 2.5-2 5-2 1.3 0 1.9.5 2.5 1'/>",
 "alarm-clock": "<circle cx='12' cy='13' r='8'/><path d='M12 9v4l2 2'/><path d='M5 3 2 6'/><path d='m22 6-3-3'/><path d='M6.38 18.7 4 21'/><path d='M17.64 18.67 20 21'/>",
 "list-music": "<path d='M16 5H3'/><path d='M11 12H3'/><path d='M11 19H3'/><path d='M21 16V5'/><circle cx='18' cy='16' r='3'/>",
 "scan-line": "<path d='M3 7V5a2 2 0 0 1 2-2h2'/><path d='M17 3h2a2 2 0 0 1 2 2v2'/><path d='M21 17v2a2 2 0 0 1-2 2h-2'/><path d='M7 21H5a2 2 0 0 1-2-2v-2'/><path d='M7 12h10'/>",
 "circle-plus": "<circle cx='12' cy='12' r='10'/><path d='M8 12h8'/><path d='M12 8v8'/>",
 "dot": "<circle cx='12.1' cy='12.1' r='1'/>",
 "settings-2": "<path d='M14 17H5'/><path d='M19 7h-9'/><circle cx='17' cy='17' r='3'/><circle cx='7' cy='7' r='3'/>",
 "flower-2": "<path d='M12 5a3 3 0 1 1 3 3m-3-3a3 3 0 1 0-3 3m3-3v1M9 8a3 3 0 1 0 3 3M9 8h1m5 0a3 3 0 1 1-3 3m3-3h-1m-2 3v-1'/><circle cx='12' cy='8' r='2'/><path d='M12 10v12'/><path d='M12 22c4.2 0 7-1.667 7-5-4.2 0-7 1.667-7 5Z'/><path d='M12 22c-4.2 0-7-1.667-7-5 4.2 0 7 1.667 7 5Z'/>"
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
const statusbar = `<div class="rs-status" aria-hidden="true"><span>15:30</span><svg width="69" height="14" viewBox="0 0 69 14" fill="currentColor">
<rect y="8" width="3.1" height="4.5" rx=".9"/><rect x="4.5" y="6" width="3.1" height="6.5" rx=".9"/><rect x="9" y="3.5" width="3.1" height="9" rx=".9"/><rect x="13.5" y="1.1" width="3.1" height="11.4" rx=".9"/>
<path d="M22 4q8-7 16 0l-2 2q-6-5-12 0zm3 3q5-4.4 10 0l-2 2q-3-2.6-6 0zm3 3q2-2 4 0l-2 2.8z"/>
<rect x="43.5" y="1.4" width="22" height="11" rx="3.3" fill="none" stroke="currentColor" opacity=".55"/><rect x="45.1" y="3" width="18.8" height="7.8" rx="1.7"/><path d="M67 5q3 2 0 4z"/></svg></div>`
const mascot = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 192 168" fill="none">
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
const buddy=()=>mascot
let ringMarkup
function drawDial(){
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
 ringMarkup=`<svg class="contour" viewBox="0 0 340 340" fill="none" aria-hidden="true"><defs><linearGradient id="rs-prism" x1=".1" x2=".82" y1=".22" y2=".95"><stop stop-color="#75f0ff"/><stop offset=".34" stop-color="#90ffce"/><stop offset=".68" stop-color="#5cddce"/><stop offset="1" stop-color="#6290ff"/></linearGradient></defs><g class="ribbons" stroke="url(#rs-prism)">${ribbons}</g><g stroke="#bafdef">${ticks}</g><circle cx="170" cy="76" r="2.7" fill="#baffdc"/></svg>`
 return ringMarkup
}
let dialID=0
const dial=()=>drawDial().replaceAll("rs-prism","p"+(++dialID))
