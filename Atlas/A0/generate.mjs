// Original design-atlas generator. Not the production Swift renderer.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'../..');
const tokens=JSON.parse(fs.readFileSync(path.join(root,'Design/Tokens/atlas-tokens.json'),'utf8'));
const profiles=JSON.parse(fs.readFileSync(path.join(root,'Atlas/A0/profile-inputs.json'),'utf8'));
function buildAtlas(tokens,profiles){
const out={},manifest=[],T=tokens.foundation,M=T.layout.margin, W=800;
const months=["January","February","March","April","May","June","July","August","September","October","November","December"],wd=["Mon","Tue","Wed","Thu","Fri","Sat","Sun"], dayms=86400000;
const d0=(y,m,d=1)=>new Date(Date.UTC(y,m-1,d)),add=(d,n)=>new Date(+d+n*dayms),iso=d=>d.toISOString().slice(0,10),dow=d=>(d.getUTCDay()+6)%7,days=(y,m)=>d0(y,m+1,0).getUTCDate(),dateText=d=>`${d.getUTCDate()} ${months[d.getUTCMonth()].slice(0,3)}`;
const e=x=>String(x).replaceAll("&","&amp;").replaceAll("<","&lt;").replaceAll(">","&gt;").replaceAll('"',"&quot;"), f=x=>Number(x.toFixed(3));
function colorContrast(a,b){const l=c=>{const v=c.slice(1).match(/../g).map(x=>parseInt(x,16)/255).map(v=>v<=.04045?v/12.92:((v+.055)/1.055)**2.4);return v[0]*.2126+v[1]*.7152+v[2]*.0722};let x=l(a),y=l(b);return (Math.max(x,y)+.05)/(Math.min(x,y)+.05)}
const contrast={};for(const [name,t] of Object.entries(tokens.themes)){contrast[name]={ink:colorContrast(t.ink,t.paper),muted:colorContrast(t.muted,t.paper),accent:colorContrast(t.accent,t.paper)};if(Object.values(contrast[name]).some(x=>x<4.5))throw Error("contrast "+name)}
function make(id,profile,mode,theme,subtitle,draw,height=480,extra={}){
const t=tokens.themes[theme];let s=[],cellDates=new Set();
const tx=(x,y,v,size=T.type.body,opts={})=>s.push(`<text x="${f(x)}" y="${f(y)}" font-family="${e(opts.display?t.fontDisplay:t.fontText)}" font-size="${f(size)}" fill="${opts.fill||t.ink}" text-anchor="${opts.anchor||"start"}"${opts.weight?` font-weight="${opts.weight}"`:""}${opts.letter?` letter-spacing="${opts.letter}"`:""}${opts.tabular?' style="font-variant-numeric:tabular-nums"':""}>${e(v)}</text>`);
const rect=(x,y,w,h,fill="none",stroke="none",rx=0)=>s.push(`<rect x="${f(x)}" y="${f(y)}" width="${f(w)}" height="${f(h)}" rx="${rx}" fill="${fill}" stroke="${stroke}" stroke-width="${T.stroke.hairline}"/>`);
const line=(x,y,X,Y,stroke=t.rule,sw=T.stroke.hairline)=>s.push(`<line x1="${f(x)}" y1="${f(y)}" x2="${f(X)}" y2="${f(Y)}" stroke="${stroke}" stroke-width="${sw}"/>`);
const circle=(x,y,r,fill="none",stroke="none",sw=1)=>s.push(`<circle cx="${f(x)}" cy="${f(y)}" r="${f(r)}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}"/>`);
const path=(d,fill="none",stroke="none",sw=1)=>s.push(`<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${sw}" stroke-linecap="round" stroke-linejoin="round"/>`);
const glyph=(x,y,k=0,size=5)=>{if(k%3===0)circle(x,y,size,t.accent);else if(k%3===1)path(`M${f(x)} ${f(y-size)}L${f(x+size)} ${f(y)}L${f(x)} ${f(y+size)}L${f(x-size)} ${f(y)}Z`,t.warm);else{line(x-size,y,x+size,y,t.secondary,2);line(x,y-size,x,y+size,t.secondary,2)}};
const point=(cx,cy,r,a)=>[f(cx+r*Math.sin(a*Math.PI/180)),f(cy-r*Math.cos(a*Math.PI/180))];
const arc=(cx,cy,r,a,b,stroke,sw)=>{const [x,y]=point(cx,cy,r,a),[X,Y]=point(cx,cy,r,b);path(`M${x} ${y} A${r} ${r} 0 ${b-a>180?1:0} 1 ${X} ${Y}`,"none",stroke,sw)};
const dates=(first,n)=>Array.from({length:n},(_,i)=>add(first,i));
function dateGroup(d,fn){const key=iso(d);cellDates.add(key);s.push(`<g data-date="${key}">`);fn();s.push("</g>")}
const selected=d=>d.getUTCMonth()===11&&[7,8,9,16,24,25,26].includes(d.getUTCDate());
function month(x,y,w,h,year,m,style="structure",small=false){
 const n=days(year,m), start=dow(d0(year,m)), rows=Math.ceil((start+n)/7), cw=w/7, heading=small?18:32, label=small?17:28, ch=(h-heading-label)/rows;
 tx(x,y+heading*.7,months[m-1],small?15:T.type.period,{display:true}); if(!small)tx(x+w,y+heading*.7,year,14,{anchor:"end",fill:t.muted});
 for(let k=0;k<7;k++)tx(x+(k+.5)*cw,y+heading+label*.62,small?wd[k][0]:wd[k],small?10:T.type.weekday,{anchor:"middle",fill:t.muted});
 line(x,y+heading+label-3,x+w,y+heading+label-3);
 for(let d=1;d<=n;d++){
 const dt=d0(year,m,d),i=start+d-1,c=i%7,rr=Math.floor(i/7),xx=x+c*cw,yy=y+heading+label+rr*ch;
 dateGroup(dt,()=>{
 if(style==="content"){rect(xx+1,yy+1,cw-2,ch-2,t.paper,t.rule,3);tx(xx+8,yy+17,d,14,{weight:600,tabular:true});const events={4:["Museum"],9:["Book fair"],16:["Exhibition","opening"],24:["Winter","concert"],25:["Family"],26:["Walk"]};if(events[d])events[d].forEach((a,j)=>tx(xx+8,yy+34+j*15,a,11,{fill:t.accent}));}
 else{if(style==="highlight"&&selected(dt))rect(xx+2,yy+2,cw-4,ch-4,t.accentSoft,"none",3);tx(xx+cw/2,yy+ch*(style==="annotation"?.47:.62),d,small?12:T.type.day,{anchor:"middle",tabular:true,fill:c>=5?t.muted:t.ink,weight:style==="highlight"&&selected(dt)?600:undefined});if(style==="annotation"&&[4,9,16,24,25,26].includes(d)){const count=d===16?3:1;for(let j=0;j<count;j++)glyph(xx+cw/2+(j-(count-1)/2)*13,yy+ch*.78,j,small?2:4)}}
 });
 }
}
function weekGrid(first,n,x,y,w,h,style="structure"){
 const offset=dow(first),nr=Math.ceil((offset+n)/7),cw=w/7,ch=h/nr;
 wd.forEach((v,i)=>tx(x+(i+.5)*cw,y-10,v,12,{anchor:"middle",fill:t.muted}));
 dates(first,n).forEach((dt,i)=>{const j=offset+i,c=j%7,rr=Math.floor(j/7),xx=x+c*cw,yy=y+rr*ch;dateGroup(dt,()=>{rect(xx+1,yy+1,cw-2,ch-2,style==="highlight"&&selected(dt)?t.accentSoft:t.paper,t.rule,3);tx(xx+9,yy+Math.min(21,ch*.52),dt.getUTCDate(),16,{tabular:true,weight:600});if(dt.getUTCDate()===1||i===0)tx(xx+cw-8,yy+Math.min(21,ch*.52),months[dt.getUTCMonth()].slice(0,3),11,{anchor:"end",fill:t.muted});if(style==="content"&&i%2===0)tx(xx+9,yy+Math.min(40,ch*.82),["Museum","Concert","Reading","Gallery"][i%4],11,{fill:t.accent});});if(i>0&&dt.getUTCDate()===1){line(xx,yy,xx+cw,yy,t.accent,2);line(xx,yy,xx,yy+ch,t.accent,2)}});
}
function yearWeek(year,x,y,w,h,heat=false,marks=true){
 const first=d0(year,1),n=days(year,2)===29?366:365,off=dow(first),nc=Math.ceil((off+n)/7),cw=w/nc,ch=h/7;
 wd.forEach((v,i)=>tx(x-9,y+(i+.7)*ch,v,11,{anchor:"end",fill:t.muted}));
 dates(first,n).forEach((dt,i)=>{const j=off+i,xx=x+Math.floor(j/7)*cw,yy=y+j%7*ch;dateGroup(dt,()=>{const v=(i*17+Math.floor(i/7)*13)%5;rect(xx+1,yy+1,cw-2,ch-2,heat?(i%41===0?t.missing:v===0?t.paper:v<3?t.accentSoft:t.accent):(marks&&selected(dt))?t.accent:t.accentSoft,heat&&v===0&&i%41!==0?t.rule:"none",1.5);if(heat&&i%41===0)line(xx+2,yy+2,xx+cw-2,yy+ch-2,t.muted,.9);if(dt.getUTCDate()===1){if(dt.getUTCMonth()===0||Math.floor(j/7)>1)tx(xx,y-16,months[dt.getUTCMonth()].slice(0,3),10,{fill:t.muted});line(xx,yy,xx+cw,yy,t.ink,1.3);line(xx,yy,xx,yy+ch,t.ink,1.3)}})});
}
function wheel(year,layered=false,weekly=false){
 const cx=400,cy=270,N=weekly?7:12,n=days(year,2)===29?366:365;let cum=0;
 for(let j=0;j<N;j++){let k=weekly?1:days(year,j+1),a=weekly?j*360/7:cum*360/n,b=weekly?(j+1)*360/7:(cum+k)*360/n;arc(cx,cy,layered?104:112,a+.5,b-.5,t.season[Math.floor(j/N*4)],layered?28:40);const [x,y]=point(cx,cy,layered?154:149,(a+b)/2);tx(x,y+4,weekly?wd[j]:months[j].slice(0,3),13,{anchor:"middle",fill:t.ink});cum+=k}
 if(layered){let start=0;for(let q=0;q<4;q++){const len=[1,2,3].reduce((a,m)=>a+days(year,q*3+m),0);arc(cx,cy,69,start*360/n+.7,(start+len)*360/n-.7,t.season[q],24);start+=len}for(let i=0;i<n;i++)arc(cx,cy,126,i*360/n+.15,(i+1)*360/n-.15,t.rule,8)}
 tx(cx,cy+8,weekly?"W51":year,layered?27:34,{display:true,anchor:"middle"});tx(cx,cy+26,weekly?"14–20 DEC":layered?"DAY-PROPORTIONAL":"CALENDAR YEAR",10,{anchor:"middle",fill:t.muted});
}
function clock(cx,cy,r,h,m,sec=null){circle(cx,cy,r,t.paper,t.rule,1.2);for(let i=0;i<60;i++){let p=point(cx,cy,r-(i%5===0?10:5),i*6),q=point(cx,cy,r-1,i*6);line(...p,...q,i%5===0?t.ink:t.rule,i%5===0?1.7:.8)}for(let i=1;i<=12;i++){let p=point(cx,cy,r-25,i*30);tx(p[0],p[1]+4,i,14,{display:true,anchor:"middle"})}if(m===null){arc(cx,cy,r-14,h%12*30+.5,(h%12+1)*30-.5,t.accent,8)}else{line(cx,cy,...point(cx,cy,r*.52,(h%12+m/60+(sec||0)/3600)*30),t.ink,4);line(cx,cy,...point(cx,cy,r*.75,(m+(sec||0)/60)*6),t.accent,2.7);if(sec!==null)line(cx,cy,...point(cx,cy,r*.84,sec*6),t.warm,1.2);circle(cx,cy,4,t.ink)}}
rect(0,0,W,height,t.paper);tx(M,36,"SWIFT TEMPORAL GRAPHICS",11,{fill:t.muted,letter:2.1});tx(M,78,profile.title,T.type.title,{display:true});tx(M,98,subtitle,12,{fill:t.muted});line(M,T.layout.header,W-M,T.layout.header);
draw({tx,rect,line,circle,path,glyph,month,weekGrid,yearWeek,wheel,clock,arc,point,dateGroup,dates,t,height});
line(M,height-T.layout.footer,W-M,height-T.layout.footer);tx(M,height-12,`ATLAS A0  /  ${id.toUpperCase()}  /  ${mode.toUpperCase()}`,10,{fill:t.muted,letter:.6});tx(W-M,height-12,"STATIC REFERENCE",10,{anchor:"end",fill:t.muted});
const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${height}" viewBox="0 0 ${W} ${height}" role="img"><title>${e(profile.title+" — "+subtitle)}</title><desc>${e("Original static reference design. "+mode+" mode; "+theme+" theme. Not a Swift renderer result.")}</desc>${s.join("\n")}</svg>\n`;
if(/NaN|Infinity|<script|on(click|load)=|<foreignObject/.test(svg))throw Error("invalid SVG "+id);
const file=`Atlas/A0/SVG/${id}.svg`;out[file]=svg;manifest.push({id,profile:profile.id,mode,theme,subtitle,file:`SVG/${id}.svg`,width:W,height,uniqueCivilDateAnchors:cellDates.size,...extra});
}
const pMap=Object.fromEntries(profiles.map(p=>[p.id,p]));
const create=(id,mode,subtitle,draw,height=480,theme="editorial",suffix="",extra={})=>{const p=pMap[id];if(!p||!p.modes.includes(mode))throw Error("profile/mode "+id);make(id.replaceAll(".","-")+suffix,p,mode,theme,subtitle,draw,height,extra)};
create("calendar.day-card","structure","Wednesday · 16 December 2026",({tx,line,t,dateGroup})=>dateGroup(d0(2026,12,16),()=>{tx(400,165,"DECEMBER",16,{anchor:"middle",letter:4,fill:t.accent});tx(400,328,"16",156,{display:true,anchor:"middle"});line(342,346,458,346,t.accent,1);tx(400,377,"WEDNESDAY",18,{anchor:"middle",letter:3});tx(400,404,"2026  /  ISO WEEK 51",12,{anchor:"middle",fill:t.muted})}));
create("calendar.day-folio","content","A date with a bounded editorial body",({tx,rect,line,glyph,t,dateGroup})=>dateGroup(d0(2026,12,16),()=>{tx(70,254,"16",120,{display:true});tx(78,287,"WEDNESDAY",15,{letter:2,fill:t.accent});tx(78,314,"DECEMBER 2026",14,{fill:t.muted});line(305,144,305,411,t.rule,1);glyph(350,179,1,7);tx(367,185,"Winter exhibition",25,{display:true});tx(348,231,"Opening of the winter collection",16);tx(348,255,"Gallery notes and selected works.",14,{fill:t.muted});rect(348,280,304,100,t.accentSoft);tx(365,316,"An editorial space for a",14);tx(365,339,"short note or static illustration.",14)}));
create("calendar.week-strip","highlight","ISO week 51 · 14–20 December 2026",({tx,rect,t,dateGroup})=>{for(let i=0;i<7;i++)dateGroup(d0(2026,12,14+i),()=>{const x=40+i*103;rect(x,151,98,217,i===2?t.accentSoft:t.paper,t.rule,4);tx(x+49,187,wd[i],15,{anchor:"middle",fill:t.muted});tx(x+49,265,14+i,42,{display:true,anchor:"middle",weight:i===2?600:400});tx(x+49,312,"DEC",11,{anchor:"middle",letter:2,fill:t.muted})})});
create("calendar.week-grid","content","ISO week 51 · editorial day panels",({weekGrid})=>weekGrid(d0(2026,12,14),7,40,151,720,244,"content"));
create("calendar.month-grid","structure","Gregorian calendar · Monday-first",({month})=>month(70,126,660,294,2026,12));
create("calendar.month-folio","content","December 2026 · short supplied notes",({month})=>month(40,123,720,405,2026,12,"content"),590);
create("calendar.month-list","content","December 2026 · complete chronological month",({tx,line,t,dateGroup})=>{for(let i=1;i<=31;i++){const col=Math.floor((i-1)/16),row=(i-1)%16,x=40+col*365,y=145+row*23;dateGroup(d0(2026,12,i),()=>{tx(x+5,y,i,13,{display:true,tabular:true});tx(x+43,y,wd[dow(d0(2026,12,i))],11,{fill:t.muted});const a={4:"Museum",9:"Book fair",16:"Exhibition opening",24:"Winter concert",25:"Family",26:"Walk"};if(a[i])tx(x+95,y,a[i],12,{fill:t.accent});line(x,y+7,x+345,y+7)})}},565);
create("calendar.multi-month","structure","November 2026 — January 2027",({month})=>{[[2026,11],[2026,12],[2027,1]].forEach(([y,m],i)=>{month(40+i*245,150,230,220,y,m,"structure",true)})});
create("calendar.quarter","structure","Q4 2026 · Gregorian quarter",({month})=>[10,11,12].forEach((m,i)=>month(40+i*245,150,230,220,2026,m,"structure",true)));
create("calendar.half-year","structure","July–December 2026 · declared calendar half-year",({month})=>{for(let i=0;i<6;i++)month(40+i%3*245,125+Math.floor(i/3)*204,230,190,2026,7+i,"structure",true)},570);
create("calendar.year","structure","Gregorian leap year · 366 civil days",({month})=>{for(let i=0;i<12;i++)month(40+i%3*245,125+Math.floor(i/3)*172,225,164,2024,i+1,"structure",true)},870);
create("calendar.year-day-matrix","highlight","2026 · ordinal day columns by month",({tx,rect,t,dateGroup})=>{for(let d=1;d<=31;d++)if(d===1||d%5===0)tx(112+(d-.5)*20.4,139,d,10,{anchor:"middle",fill:t.muted});for(let m=1;m<=12;m++){const y=150+(m-1)*21;tx(40,y+14,months[m-1].slice(0,3),12);for(let d=1;d<=days(2026,m);d++)dateGroup(d0(2026,m,d),()=>rect(112+(d-1)*20.4,y,18.3,18,(m===7&&d>=13&&d<=26)||(m===12&&d>=24)?t.accent:t.accentSoft,"none",2))}});
create("calendar.year-week-grid","highlight","2026 · week columns / weekday rows",({yearWeek,tx,t})=>{yearWeek(2026,83,165,675,189,false);tx(83,394,"Highlighted days: supplied December selections",12,{fill:t.muted})});
create("calendar.multi-year","structure","2026 and 2027 · aligned annual panels",({yearWeek,tx})=>{tx(82,145,"2026",16,{display:true});yearWeek(2026,82,169,675,112,false,false);tx(82,315,"2027",16,{display:true});yearWeek(2027,82,340,675,112,false,false)},510);
create("calendar.period-strip","highlight","December 2026 · continuous day units",({tx,rect,t,dateGroup})=>{for(let i=0;i<31;i++)dateGroup(d0(2026,12,i+1),()=>{const x=40+i%16*45,y=150+Math.floor(i/16)*118;rect(x,y,42,102,[6,7,8,15,23,24,25].includes(i)?t.accentSoft:t.paper,t.rule,3);tx(x+21,y+35,i+1,17,{anchor:"middle",tabular:true});tx(x+21,y+62,wd[dow(d0(2026,12,i+1))],10,{anchor:"middle",fill:t.muted})})});
create("calendar.period-grid","structure","2026 · twelve month-granular cells",({tx,rect,t})=>{for(let i=0;i<12;i++){let x=40+i%4*180,y=132+Math.floor(i/4)*96;rect(x+2,y,175,88,t.paper,t.rule,4);tx(x+15,y+35,months[i],19,{display:true});tx(x+15,y+61,`${days(2026,i+1)} days`,12,{fill:t.muted})}});
create("calendar.period-panels","content","2026 · four quarter-granular editorial panels",({tx,rect,glyph,t})=>{["Q1","Q2","Q3","Q4"].forEach((q,i)=>{let x=40+i%2*360,y=130+Math.floor(i/2)*148;rect(x+2,y,354,139,t.accentSoft,"none",4);tx(x+17,y+40,q,28,{display:true});glyph(x+315,y+36,i,10);tx(x+17,y+72,months[i*3]+" — "+months[i*3+2],16);tx(x+17,y+106,["Winter reading","Spring exhibitions","Summer journeys","Year in review"][i],13,{fill:t.accent})})});
create("calendar.radial-year","structure","2026 · day-proportional month sectors",({wheel})=>wheel(2026),510);
create("calendar.radial-week","structure","ISO week 51 · seven equal civil day sectors",({wheel})=>wheel(2026,false,true),510);
create("calendar.day-hour-grid","annotation","Nominal civil day · 24 discrete hour cells",({tx,rect,glyph,t})=>{for(let h=0;h<24;h++){let x=40+h%8*90,y=133+Math.floor(h/8)*93;rect(x+2,y,85,87,h<6||h>=22?t.secondarySoft:t.paper,t.rule,3);tx(x+10,y+25,String(h).padStart(2,"0")+":00",14,{tabular:true});if([7,12,18].includes(h))glyph(x+44,y+55,h,8)}});
function agenda(draw,cols){const {tx,rect,line,t}=draw,x=98,y=155,w=662,h=264,cw=w/cols.length;cols.forEach((c,i)=>tx(x+(i+.5)*cw,138,c,13,{anchor:"middle",fill:t.muted}));for(let hour=8;hour<=18;hour+=2){const yy=y+(hour-8)/10*h;tx(x-12,yy+4,`${hour}:00`,11,{anchor:"end",fill:t.muted});line(x,yy,x+w,yy)}const events=[[9,10.5,"Lecture"],[11,12,"Workshop"],[14,15.5,"Concert"]];cols.forEach((c,i)=>{events.forEach(([a,b,label],j)=>{if((i+j)%4===3)return;let yy=y+(a-8)/10*h;rect(x+i*cw+3,yy,cw-6,(b-a)/10*h,t.accentSoft,"none",3);tx(x+i*cw+9,yy+16,label,11,{fill:t.ink})})})}
create("calendar.day-agenda","content","16 December 2026 · supplied event intervals",d=>agenda(d,["Wednesday · 16 Dec"]));
create("calendar.week-timetable","content","Reference week · supplied civil times, no allocations",d=>agenda(d,["Mon","Tue","Wed","Thu","Fri"]));
create("calendar.multi-day-agenda","content","18–20 December 2026 · supplied programme",d=>agenda(d,["Fri 18","Sat 19","Sun 20"]));
create("calendar.agenda-list","content","16 December 2026 · chronological programme",({tx,line,t})=>{[["09:00","Lecture"],["11:00","Workshop"],["14:00","Concert"],["16:30","Closing remarks"]].forEach(([time,label],i)=>{let y=162+i*65;tx(70,y,time,21,{display:true,fill:t.accent});tx(230,y,label,20);line(70,y+20,730,y+20)})});
create("clock.day-cycle","highlight","Nominal 24-hour dial · supplied time intervals",({arc,point,tx,circle,t})=>{circle(400,270,112,"none",t.rule,28);[[0,6,t.secondary],[7,9,t.warm],[12,14,t.accent],[18,21,t.accent],[22,24,t.secondary]].forEach(([a,b,c])=>arc(400,270,112,a*15+.3,b*15-.3,c,25));for(let h=0;h<24;h+=3){let [x,y]=point(400,270,143,h*15);tx(x,y+4,String(h).padStart(2,"0"),12,{anchor:"middle"})}tx(400,278,"24h",34,{display:true,anchor:"middle"})},510);
create("clock.analog","structure","Supplied civil time · 10:10:30",({clock,tx,t})=>{clock(400,263,128,10,10,30);tx(400,415,"10:10:30",18,{anchor:"middle",fill:t.muted,tabular:true})});
create("clock.digital","structure","Supplied minute-granular time",({tx,t})=>{tx(400,302,"10:10",126,{display:true,anchor:"middle",tabular:true});tx(400,348,"HOURS  /  MINUTES",14,{anchor:"middle",letter:3,fill:t.muted})});
create("clock.world","structure","Three explicitly supplied civil readings",({clock,tx,t})=>{[[170,"New York",5,10],[400,"Berlin",11,10],[630,"Tokyo",19,10]].forEach(([x,label,h,m])=>{clock(x,255,90,h,m);tx(x,378,label,18,{display:true,anchor:"middle"});tx(x,404,`${String(h).padStart(2,"0")}:${m}`,14,{anchor:"middle",fill:t.muted,tabular:true})})});
create("calendar.continuous-week-grid","highlight","21 December 2026 — 17 January 2027",({weekGrid})=>weekGrid(d0(2026,12,21),28,40,152,720,250,"highlight"));
create("calendar.week-hour-matrix","structure","Seven nominal weekdays × 24 hours · synthetic measurements",({tx,rect,line,t})=>{for(let h=0;h<24;h++)if(h%3===0||h===23)tx(92+h*27.5,145,String(h).padStart(2,"0"),11,{anchor:"middle",fill:t.muted});for(let i=0;i<7;i++){tx(40,172+i*32,wd[i],12,{fill:t.muted});for(let h=0;h<24;h++){let x=78+h*27.5,y=153+i*32;const v=(h*3+i*11)%5;rect(x+1,y+1,25.5,29,(i*24+h)%23===0?t.missing:v===0?t.paper:v<3?t.accentSoft:t.accent,t.rule,2);if((i*24+h)%23===0)line(x+4,y+4,x+22,y+26,t.muted,1)}}[[t.paper,"0"],[t.accentSoft,"Low"],[t.accent,"High"],[t.missing,"Missing / slash"]].forEach(([c,l],i)=>{rect(80+i*165,397,20,16,c,t.rule,2);tx(106+i*165,410,l,11,{fill:t.muted})})},480,"editorial","",{binding:"binding.activity-heatmap",syntheticData:true});
create("calendar.layered-year-wheel","structure","Leap year 2024 · 366 angular day units",({wheel})=>wheel(2024,true,false),510);
for(const theme of Object.keys(tokens.themes))create("calendar.month-grid","highlight","December 2026 · identical supplied selection",({month})=>month(70,126,660,294,2026,12,"highlight"),480,theme,`-highlight-${theme}`);
create("calendar.month-grid","annotation","December 2026 · one to three supplied symbols",({month})=>month(70,126,660,294,2026,12,"annotation"),480,"editorial","-annotation");
create("calendar.year-week-grid","structure","2026 · synthetic data · missing is not zero",({yearWeek,tx,rect,line,t})=>{yearWeek(2026,83,165,675,189,true);[[t.paper,"0"],[t.accentSoft,"Low"],[t.accent,"High"],[t.missing,"Missing"]].forEach(([c,l],i)=>{const x=83+i*160;rect(x,390,19,17,c,t.rule);if(i===3)line(x+2,392,x+17,405,t.muted,1);tx(x+25,403,l,12,{fill:t.muted})})},480,"monochrome","-heatmap",{binding:"binding.activity-heatmap",syntheticData:true});
create("clock.analog","structure","Hour-granular reading · hour sector, no hands",({clock})=>clock(400,263,128,10,null),480,"editorial","-hour");
create("clock.analog","structure","Minute-granular reading · no seconds hand",({clock})=>clock(400,263,128,10,10),480,"editorial","-minute");
const uniqueProfiles=new Set(manifest.map(m=>m.profile));
if(uniqueProfiles.size!==profiles.length||manifest.length!==40)throw Error("atlas coverage "+manifest.length);
const counts=Object.fromEntries(manifest.map(m=>[m.id,m.uniqueCivilDateAnchors]));
for(const [k,v] of Object.entries({"calendar-month-grid":31,"calendar-month-folio":31,"calendar-year":366,"calendar-year-day-matrix":365,"calendar-year-week-grid":365,"calendar-multi-year":730,"calendar-continuous-week-grid":28,"calendar-month-list":31}))if(counts[k]!==v)throw Error("date anchors "+k+" "+counts[k]);
return {out,manifest,contrast};
}
const result=buildAtlas(tokens,profiles);
for (const [file,content] of Object.entries(result.out)) {const p=path.join(root,file); if(process.argv.includes('--check')){if(fs.readFileSync(p,'utf8')!==content)throw Error('mismatch '+file)}else{fs.mkdirSync(path.dirname(p),{recursive:true});fs.writeFileSync(p,content)}}
const manifest=JSON.stringify({revision:'A0',status:'static-design-reference-not-qualified',profileCount:profiles.length,specimenCount:result.manifest.length,entries:result.manifest},null,2)+'\n';
const p=path.join(root,'Atlas/A0/manifest.json'); if(process.argv.includes('--check')){if(fs.readFileSync(p,'utf8')!==manifest)throw Error('manifest mismatch')}else fs.writeFileSync(p,manifest);
console.log(JSON.stringify({profiles:profiles.length,svgCount:result.manifest.length,contrast:result.contrast},null,2));
