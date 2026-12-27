const paths={plus:'M12 5v14M5 12h14',close:'M5 5l14 14M19 5L5 19',prev:'M15 5l-7 7 7 7',next:'M9 5l7 7-7 7',paint:'M12 22a10 10 0 1 1 10-10c0 5-5 4-7 4s-1 3-1 4q0 2-2 2M6 11h.1M9 7h.1M15 7h.1M18 11h.1',print:'M6 9V3h12v6M6 17H3V9h18v8h-3M6 14h12v7H6zM17 11.5h1',home:'M3 10l9-7 9 7v11h-7v-7h-4v7H3Z',food:'M6 3v18M3 3v5q3 4 6 0V3M18 21V3q-5 3-4 11h4',travel:'M4 16h16L18 6H6L4 16ZM3 11h18M6 16v3M18 16v3M7 14h.2M17 14h.2',shop:'M4 8h16l1 13H3zM8 10V6a4 4 0 0 1 8 0v4',other:'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z',money:'M3 6h18v14H3zM3 6l14-3v3M21 11h-6v4h6',save:'M12 21S2 14 2 8a5 5 0 0 1 10-1 5 5 0 0 1 10 1C22 14 12 21 12 21Z',edit:'M4 16L17 3l4 4L8 20l-5 1zM14 6l4 4',trash:'M4 6h16M10 3h4M6 6l1 15h10l1-15M10 10v7M14 10v7',eye:'M2 12q10-16 20 0-10 16-20 0zM15 12a3 3 0 1 0-6 0a3 3 0 1 0 6 0'}
function ic(n,s=17){return '<svg class="ico" width="'+s+'" height="'+s+'" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="'+paths[n]+'"/></svg>'}
const scenery=`<svg class="land" viewBox="0 0 340 150" preserveAspectRatio="xMaxYMax meet" aria-hidden="true"><defs>
<linearGradient id="fade"><stop stop-color="#dceada"/><stop stop-color="#dceada" offset=".14"/><stop stop-color="#dceada" stop-opacity="0" offset=".62"/></linearGradient>
<linearGradient id="sky" x2="0" y2="1"><stop stop-color="#dceada"/><stop offset="1" stop-color="#fff3cc"/></linearGradient>
<path id="pine" d="M0 0l-5 13h3l-6 11h4l-6 12h8v7h4v-7h8L4 24h4L2 13h3Z"/></defs>
<path fill="url(#sky)" d="M0 0h340v150H0z"/><circle cx="243" cy="51" r="27" fill="#f6be69"/>
<path fill="#afccab" d="M38 89L139 46l28 17 20-6 58 27 51-43 13 5 47-26v130H30z"/>
<path fill="#82ac92" d="M49 43q52 0 99 32l73 18q40-18 87-29l43-23v100H0Z"/>
<path fill="#609680" d="M80 76Q132 64 175 83l46 13 75 1 53-26v78H0Z"/>
<path fill="#b2d3bc" d="M0 99h340v51H0z"/><path fill="#f8e4a1" d="M199 101h77l-52 3 33 1-38 2 44 3-52 1 22 3-54 4 42-7-25-3 19-3-47-2z"/>
<path fill="#367660" d="M340 67l-25 10-30 24-38 14 93-6z"/>
<path fill="#205849" d="M340 101l-22-2-61 21-64 6-48 24h195z"/>
${[312,279,332,290,326,252,306,223,320,340,285,266].map((x,i)=>'<use href="#pine" fill="'+(i<5?'#397763':'#164d42')+'" transform="translate('+x+' '+(125-(x-210)*.17-(i<5?26:0))+') scale('+(.55+(x%7)*.13)+') translate(0 -40)"/>').join('')}
<path stroke="#315345" stroke-width="1.6" fill="none" stroke-linecap="round" d="M167 32q5-1 8 3 2-6 8-7m12-9q4 0 6 3 3-4 7-4m-10 23q4 0 6 3 3-4 7-4"/><path fill="url(#fade)" d="M0 0h340v150H0z"/></svg>`

function art(type){
const pics={
House:`<path fill="#f7dfb7" d="M0 0h120v100H0z"/><circle fill="#f4b269" cx="89" cy="26" r="16"/><path fill="#9db892" d="M0 72q30-32 71-1T120 52v48H0Z"/><path fill="#fff5dd" d="M26 81V51l26-25 22 25v30Z"/><path fill="#eccb9c" d="M74 51h26v30H74z"/><path fill="#b65c3e" d="M20 54l31-32h30l24 32H72L51 31 29 54z"/><path fill="#47716b" d="M46 63h12v18H46zM35 51h8v8h-8zM59 51h8v8h-8zm22 7h11v12H81z"/><ellipse fill="#427766" cx="20" cy="57" rx="10" ry="23"/><path d="M20 57v27" stroke="#504335" stroke-width="3"/><path fill="#53856d" d="M0 81q30-13 51 3 21 4 69-10v26H0Z"/><path fill="#ffdfb0" d="M46 81h12l22 19H43z"/>`,
Trip:`<path fill="#c6e5e6" d="M0 0h120v100H0z"/><circle cx="85" cy="32" r="16" fill="#ffc070"/><path d="M0 61l21-29 41 21 26-9 32 10v26H0z" fill="#78b0ab"/><path fill="#439da8" d="M0 58h120v42H0z"/><path stroke="#fff" stroke-width="2" d="M62 66h23m-8 7h33m-84-9h14"/><path fill="#ffe2ab" d="M0 66q40 0 120 30v4H0z"/><path d="M20 85Q39 54 34 32" fill="none" stroke="#825635" stroke-width="5"/><path fill="#237467" d="M34 33Q8 31 4 49q3-25 29-20Q13 18 8 22q15-15 27 5 12-25 32-11L40 29Q66 21 74 41 57 33 38 33q16 5 13 23z"/><path fill="ivory" d="M88 59v-17l-11 17zm3-11v11h9z"/>`,
Fund:`<path fill="#dae8d9" d="M0 0h120v100H0z"/><path d="M0 90Q24 64 64 79t56-7v28H0Z" fill="#90b7a2"/><path fill="none" stroke="#2e5148" stroke-width="4" stroke-linecap="round" d="M59 17v54a8 8 0 0 0 16 0"/><path fill="#247f70" d="M18 52a42 32 0 0 1 84 0q-10-7-22 0-19-8-40 0-10-7-22 0"/><path fill="#60ac91" d="M40 52q0-25 20-32 19 8 20 32-19-8-40 0"/><path stroke="#75ac9d" stroke-width="2" d="M21 15l-3 8m16-15-3 8m59-4-3 8m21 8-3 8M30 62l-3 8m61-11-3 8m-45-7-3 8"/><circle cx="90" cy="77" r="14" fill="#ecb252"/><circle cx="90" cy="77" r="10" fill="#ffda88"/><text x="90" y="82" text-anchor="middle" fill="#8c5e22" font-size="15">₹</text>`};
return '<svg viewBox="0 0 120 100" aria-hidden="true">'+(pics[type]||pics.Fund)+'</svg>'}

