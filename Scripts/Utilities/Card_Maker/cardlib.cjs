const fs=require('fs'),path=require('path'),{canvas,load,png,dir,put}=require('./maplib.cjs'),{GlobalFonts}=require('@napi-rs/canvas')
const pd='D:/PKM TCG LEGACY/Card Maker/layers/',types=['Grass','Fire','Water','Lightning','Psychic','Fighting','Colorless','Darkness','Metal'],ink='#151924'
for(let [file,name] of Object.entries({trebuc:'CardBody',trebucbd:'CardBold',trebucbi:'CardEmph',calibri:'CardText',calibrib:'CardName',calibriz:'CardFlavor',GOTHICB:'CardHeavy',framd:'CardTitle',FRAMDCN:'CardNarrow'})){
 if(!GlobalFonts.registerFromPath('C:/Windows/Fonts/'+file+'.ttf',name))throw Error(file)
}
const sample=canvas(100,100)
function face(g,f,size){g.font=size+'px "'+f+'"'}
function width(str,f,size){face(sample,f,size);return sample.measureText(str).width}
function type(g,str,x,y,size,f='CardText',align='left',max=560,color=ink){
 if(!str)return 0
 if(typeof str!=='string')throw Error('Bad text '+str)
 g.save();let w=width(str,f,size),r=Math.min(1,max/w);if(r<.72)throw Error('Compressed '+str+' '+r)
 g.translate(x,y);g.scale(r,1);face(g,f,size);g.fillStyle=color;g.textAlign=align;g.textBaseline='alphabetic'
 g.fillText(str,0,0);g.restore()
 return w*r
}
const prices={Basic:48,'Stage 1':50,'Stage 2':50}
function segments(str,max,sz,kind,first=0){
 let out=[],line='',limit=max-first
 for(let word of str.trim().split(/\s+/).filter(Boolean)){let next=line?line+' '+word:word
  if(width(next,kind,sz)>limit){out.push(line);line=word;limit=max}else line=next}
 if(line)out.push(line)
 return out
}
function flavour(g,str,x,y,w,h){
 let f='CardFlavor'
 for(let s=18.5;s>=13;s-=.25){let lines=segments(str,w,s,f),dy=s*1.035
  if(lines.length*dy<=h){
   lines.forEach((word,i)=>type(g,word,x,y+h/2+dy*(i-(lines.length-1)/2)+s*.34,s,f,'left',w))
   return s
  }}
 throw Error('flavor too long')
}
async function assets(){
 let a={},images=fs.readdirSync(pd).filter(f=>/^\d+\.png$/.test(f))
 await Promise.all(images.map(async f=>{a[parseInt(f)]=await load(pd+f)}))
 a.si1=await load('Image_Assets/Icons/Set_Icons/icon_si1.png')
 return a
}
function stamp(g,im,x,y,w,h=w){if(!im)throw Error('missing source');g.drawImage(im,x,y,w,h)}
function grad(g,x,y,w,h,colors){let gr=g.createLinearGradient(x,y,x+w,y+h);colors.forEach((c,i)=>gr.addColorStop(i/(colors.length-1),c));return gr}
function shape(g,fn,fill,stroke,wt=1){g.beginPath();fn();g.closePath();if(fill){g.fillStyle=fill;g.fill()}if(stroke){g.strokeStyle=stroke;g.lineWidth=wt;g.stroke()}}
function panel(g,x,y,w,h,col){g.fillStyle=col;g.fillRect(x,y,w,h)}
function orb(g,a,t,x,y,s){if(!types.includes(t))throw Error('type '+t);stamp(g,a[48+types.indexOf(t)],x-s/2,y-s/2,s,s)}
function cost(g,a,list,x,y,d=32){
 let n=list.length;if(!n)return
 let step=d+1
 let rows=n===1?[1]:n===2?[2]:n===3?[2,1]:n===4?[2,2]:n===5?[2,1,2]:[2,2,2]
 if(n>4){d*=.86;step=d+1}
 let k=0
 for(let [row,m] of rows.entries())for(let i=0;i<m;i++)orb(g,a,list[k++],x+(i-(m-1)*.5)*step,y+(row-(rows.length-1)*.5)*step*(n===3?.92:1),d)
 if(k!==n)throw Error(n+' energies')
}
const xs=600/743,ys=825/1043
function base(g,a,t,glaze=.5){
 g.imageSmoothingEnabled=true;g.imageSmoothingQuality='high'
 const bg=5+types.indexOf(t)
 panel(g,0,0,600,825,'#ffdb20')
 stamp(g,a[2],0,0,600,825)
 stamp(g,a[bg],26,28,548,763)
 const angle=grad(g,0,28,0,756,['rgba(255,255,249,.62)','rgba(255,255,255,.04)','rgba(255,255,255,.06)','rgba(255,255,255,.23)','rgba(255,255,255,.18)'])
 panel(g,26,28,548,763,angle)
 panel(g,26,413,548,267,grad(g,0,413,0,267,['rgba(255,255,252,0)','rgba(255,255,252,'+glaze+')','rgba(255,255,252,'+glaze+')','rgba(255,255,252,'+glaze+')','rgba(255,255,252,'+glaze+')']))
 panel(g,26,680,548,108,'rgba(255,255,247,.37)')
}
function makeArt(g,a,im,crop,stage,prior){
 let [x,y,w,h]=crop
 g.save();g.shadowOffsetY=5;g.shadowOffsetX=3;g.shadowBlur=10;g.shadowColor='rgba(43,31,20,0.48)';panel(g,54,91,492,335,'#dfac33');g.restore()
 g.drawImage(im,x,y,w,h,62,98,476,320)
 stamp(g,a[39],53,90,494,337)
 stamp(g,a[40],378,81,179,19)
 type(g,stage+' Pokémon',470,95.6,16.5,'CardEmph','center',144)
 if(stage!=='Basic'){
  stamp(g,a[43],99,48,463,5);stamp(g,a[42],15,39,180,99)
  g.save();g.beginPath();g.ellipse(62,89.2,34,32.3,0,0,Math.PI*2);g.clip()
  let [cx,cy]=prior;g.drawImage(im,cx-33,cy-31,66,62,26,55,72,68);g.restore()
 }
}
function heading(g,a,c,stage,costType=c.types[0]){
 if(stage!=='Basic'){
  type(g,stage.toUpperCase(),59,44,17.5,'CardNarrow','center',64)
  type(g,'Evolves from '+c.evolvesFrom,115,44.5,16,'CardEmph','left',187)
  type(g,'Put '+c.name+' on the '+(stage==='Stage 2'?'Stage 1 card':'Basic Pokémon'),561,44.5,16,'CardText','right',250)
 }
 let start=stage==='Basic'?49:141,peak=stage==='Basic'?78:83
 type(g,c.name,start,peak,stage==='Basic'?41:39,'CardName','left',425-start)
 type(g,c.hp+' HP',503,peak-4,26,'CardHeavy','right',82)
 orb(g,a,costType,530,stage==='Basic'?61:63.5,stage==='Basic'?39:34)
}
function ribbon(g,a,c){
 stamp(g,a[38],95,430,410,21)
 let dex=c.nationalPokedexNumbers?.[0]
 type(g,'No. '+String(dex).padStart(3,'0')+'    •    '+c.types[0]+' Pokémon',300,445.6,16.2,'CardEmph','center',350)
 stamp(g,a.si1,524,424,38)
}
function attackMeasure(a,sz,max=524){
 let name=a.name,txt=a.printed||a.text||'',amount=a.damage||'',n=(a.cost||[]).length
 let x=n===1?91:n?117:44,start=40,dm=amount?Math.min(82,Math.max(52,width(amount,'CardTitle',37)+10)):0
 let available=max+start-x-dm
 let head=Math.min(sz*1.15,24.5),tag=width(name,'CardBold',head),first=tag+7
 let lines=segments(txt,available,sz,'CardText',first)
 let step=sz*1.017,th=txt?(lines.length-1)*step+head:33,eh=n>4?86:n>=3?65:35
 let h=Math.max(th,eh,amount?41:0)
 return {a,sz,name,txt,amount,x,n,dm,available,head,tag,first,lines,step,th,h}
}
function attacks(g,a,attacks,y=455,b=675){
 let ideal=null,space=b-y,n=attacks.length
 for(let sz=n===1?23.25:22;sz>=14;sz-=.25){
  let rows=attacks.map(at=>attackMeasure(at,sz))
  let sum=rows.reduce((s,r)=>s+r.h,0),margin=(space-sum)/(n*2)
  if(margin>=4.5){ideal={rows,margin,size:sz};break}
 }
 if(!ideal)throw Error('Layout '+attacks[0].name)
 let meta=[]
 for(let [i,r] of ideal.rows.entries()){
  let {a:at,sz,name,txt,amount,x,n,dm,available,head,tag,first,lines,step,th,h}=r
  let cy=y+ideal.margin+h/2
  cost(g,a,at.cost, n===1?63:76,cy,Math.min(33,(h+2)/(n>4?2.7:n>2?2:1)-1))
  if(txt){
   let baseline=cy-(lines.length-1)*step/2+sz*.36
   type(g,name,x,baseline,head,'CardBold','left',available)
   for(let [j,s] of lines.entries()){
    let lead=j===0?first:0
    if(s&&width(s,'CardText',sz)>available-lead+.15)throw Error('wide '+s)
    type(g,s,x+lead,baseline+step*j,sz,'CardText','left',available-lead)
   }
   if(lines.filter(Boolean).join(' ')!==txt.trim().replace(/\s+/g,' '))throw Error('missing words for '+name)
  }else type(g,name,300,cy+9.5,28,'CardBold','center',available-12)
  if(amount)type(g,amount,562-dm*.5,cy+12,36,'CardTitle','center',dm-2)
  meta.push([name,r.sz,r.lines.length,amount,at.cost?.join()]);y+=h+2*ideal.margin
  if(i<ideal.rows.length-1)panel(g,41,y-.7,518,1.4,'#373537')
 }
 return meta
}
function lower(g,a,c){
 panel(g,41,679,518,1.6,'#363233')
 let last=Number(c.number),typ=c.types[0]
 let icons=15+types.indexOf(typ)
 stamp(g,a[icons],34,694,280,43)
 for(let [k,x,txt] of [['weaknesses',101,'weakness'],['resistances',262,'resistance'],['retreatCost',473,'retreat cost']]){
  type(g,txt,x,695,17,'CardName','center',140)
  let set=c[k]||[]
  if(k==='retreatCost'){
   if(!set.length)type(g,'—',x,724,22,'CardBold','center')
   set.forEach((t,i)=>orb(g,a,t,x+(i-set.length/2+.5)*30,715,28))
  }else if(set.length){
   let {type:t,value}=set[0]
   orb(g,a,t,x-12,715,28);type(g,value,x+6,721,18,'CardName','left')
  }
 }
 let l=73
 if(c.flavorText){
  g.fillStyle=grad(g,0,0,582,0,['#a06619','#ffd665','#9c6518','#ffe699','#ab6716'])
  g.fillRect(40,733,520,39)
  panel(g,42,735,516,35,'rgba(255,255,242,.85)')
  l=flavour(g,c.flavorText,48,734,505,37)
 }
 type(g,'Illus. '+c.artist,36,785.5,13.5,'CardName','left',167)
 type(g,'©1995–2001 Nintendo, Creatures, GAME FREAK.',315,785.5,12.3,'CardText','center',251)
 type(g,last+'/18',564,785.5,16,'CardName','right',52)
 return l
}
module.exports={types,face,width,type,segments,flavour,assets,stamp,grad,panel,orb,cost,base,makeArt,heading,ribbon,attackMeasure,attacks,lower,canvas,load,dir,put,png}
