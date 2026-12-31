// Drives the main paths of the app against test/server.mjs and returns what it saw
export async function run() {
const w=ms=>new Promise(r=>setTimeout(r,ms)); const $=s=>document.querySelector(s), $$=s=>[...document.querySelectorAll(s)];
const b=(t,root=document)=>[...root.querySelectorAll('button')].find(x=>x.textContent.trim()===t); const out={};
const key=(k,o={})=>dispatchEvent(new KeyboardEvent('keydown',{key:k,cancelable:true,...o}));
await w(400); if(b('TMDB Token Only')){b('TMDB Token Only').click(); await w(50); $('input').value='test-token'; b('Connect TMDB').click(); await w(2500);}
$('.hero .icon-button.outlined').click(); await w(100); out.saveFromHero=$$('.rail h2').some(x=>x.textContent==='My List');
$$('.rail .card')[1].click(); await w(900); out.title={label:$('.dialog')?.getAttribute('aria-label'),inert:$('#app').inert,eps:$$('.episode').length,rel:$$('.related-card').length,actions:$$('.title-actions button').map(x=>x.getAttribute('aria-label')||x.textContent)};
key('Escape'); await w(50); out.escapeCloses=!$('.dialog')&&!$('#app').inert;
for (const [k,t] of [['2','Series'],['3','Movies'],['4','New & Popular'],['5','My List']]) {key(k,{ctrlKey:true}); await w(250); out[t]=[$('.tabs [aria-current]')?.textContent,$('main h1')?.textContent,$$('.rail').length,$$('.grid .card').length];}
key('f',{ctrlKey:true}); await w(100); const si=$('.search-field input'); out.searchFocus=document.activeElement===si; si.value='dune'; si.dispatchEvent(new Event('input')); await w(900); out.search=$$('.grid .card').length;
si.value='zzzz'; si.dispatchEvent(new Event('input')); await w(900); out.none=$('.notice h2')?.textContent; key('Escape'); await w(100); out.back=$('.tabs [aria-current]')?.textContent;
b('Home').click(); await w(200); $$('.tabs button').at(-1).click(); await w(50); out.menu=$$('.menu button').length; b('Action').click(); await w(1200); out.genre=[$('main h1').textContent,$$('.grid .card').length]; scrollTo(0,99999); await w(1500); out.genreMore=$$('.grid .card').length;
key('Escape'); b('Home')?.click(); await w(200); $('.hero .button.round').click(); await w(3500); out.player=[$('iframe')?.src,$('.player-title')?.textContent,$('.player-cover')?.hidden]; await w(2500); key('Escape'); await w(200); out.closed=!$('.player'); out.watch=[$('.watching-foot span')?.textContent,$('.watched span')?.style.width,$('.rail h2').textContent];
$('.watching .icon-button').click(); await w(50); out.cwMenu=$$('.menu button').map(x=>x.textContent); b('Remove from Continue Watching').click(); await w(100); out.cwGone=!$('.watching');
$('.nav .icon-button:last-child').click(); await w(100); out.settings=$$('.sheet h2').map(x=>x.textContent); $('.row-button').click(); await w(100); out.about=[$$('.counts b').map(x=>x.textContent).join(),$$('.dialog').length]; key('Escape'); await w(50); key('Escape'); await w(50); out.allClosed=!$('.dialog');
return out;
}
