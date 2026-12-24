do1(){ n=$1; c=$2; pf=$3; ex=$4; chay $n 34 -xdpf "$pf" -xdjs "const w=setInterval(()=>{if(!document.getElementById('ld').hidden)return;\$('title').onclick=null;clearInterval(w);nhe=()=>{};let n=0,t=performance.now(),dv=0;const od=draw;draw=()=>{const a=performance.now();od();dv+=performance.now()-a};const f=()=>{n++;requestAnimationFrame(f)};f();setInterval(()=>{const u=performance.now();XDLOG('$n ch$c '+mode+' '+(n*1000/(u-t)).toFixed(0)+' hinh/giay, ve '+(dv/n).toFixed(1)+'ms lg'+lg+' '+(window.XDLANG||'')+' may '+JSON.stringify(window.XDMAY)+' '+cv.width);n=0;dv=0;t=u},6000);start($c).then(()=>setTimeout(()=>{document.getElementById('talk').hidden=true;seq=null;mode='sail';hud(true);G.lai=true;G.x=$c==6?8000:9900;G.l=.42;G.stop=$c==6?2:3;if($c==8){G.minh=true;G.xe=1;G.canh=1;G.dao='bich'}G.n=20;cam=G.x-VW*.4;$ex},1200))},300)"; }
OLD='{lc:2,mu:0,dc:.25}'; NEW='{lc:3,mu:1,dc:.125}'
do1 a6-cu 6 "$OLD" ""
do1 b6-moi 6 "$NEW" ""
do1 c6-khongtoi 6 "$NEW" "C.dark=null"
do1 d6-khongglow 6 "$NEW" "C.glow=null;C.dark=null;glow=()=>{}"
do1 e6-khongnuoc 6 "$NEW" "A['water-a'].i=A['water-b'].i=new Image"
do1 f6-tranh 6 "$NEW" "Promise.all(Object.values(A).map(async a=>{a.i=await createImageBitmap(a.i)}))"
do1 g8-cu 8 "$OLD" ""
do1 h8-moi 8 "$NEW" ""
do1 i8-khongden 8 "$NEW" "occ=()=>{}"
do1 j8-tranh 8 "$NEW" "Promise.all(Object.values(A).map(async a=>{a.i=await createImageBitmap(a.i)}))"
