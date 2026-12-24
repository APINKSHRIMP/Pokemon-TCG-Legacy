const {canvas,rect,load,png,dir,polygon,seeded,fs}=require('./maplib.cjs'),{face}=require('./cardlib.cjs')
const sets=[
['neo1','GENESIS',[9,1,12],['#293967','#2880a8','#ffd05b']],
['neo2','DISCOVERY',[1,13,12],['#282451','#7c478c','#bdf0bf']],
['neo3','REVELATION',[6,14,13],['#6b2634','#d27231','#ffda79']],
['neo4','DESTINY',[6,14,9],['#170e39','#553797','#82e4f1']],
['si1','SOUTHERN ISLANDS',[1,9,12],['#095c79','#17ad9d','#ffdb75']],
['vs1','VS',['Falkner','Jasmine','Clair'],['#201932','#ad293d','#ffce6b']],
['starterdeck2','NEO',[46,31,28],[]]]
let starters=[['FIRE  /  FIGHTING','#9a342c','#f57c42','#ffdd85'],['WATER  /  SHOCK','#1c467f','#3693c1','#fff08c'],['GRASS  /  PSY','#23544e','#4f9b66','#e6a5ff']]
function gradient(g,x,y,u,v,seq){let c=g.createLinearGradient(x,y,u,v);seq.forEach((z,i)=>c.addColorStop(i/(seq.length-1),z));return c}
async function logo(){
let a=await load('D:/PKM TCG LEGACY/Backups/Pack art before 24 December 2026/starterdeck1_a.png'),g=canvas(380,190);g.drawImage(a,38,21,380,190,0,0,380,190)
let o=g.getImageData(0,0,380,190),p=o.data
for(let j=0;j<p.length;j+=4){let y=Math.floor(j/1520),x=j/4%380,[r,l,b]=p.subarray(j,j+3)
if(y<138?(b-r>50&&b-l>19||r>160&&l>105&&b<120):(x>46&&x<340&&y>=140&&y<=188))continue;p[j+3]=0}
g.putImageData(o,0,0);return g.canvas}
function text(g,t,x,y,size,c,max=400,font='CardHeavy',stroke=0){face(g,font,size);g.textAlign='center';g.lineJoin='round';g.lineWidth=stroke;g.strokeStyle='#121a32';if(stroke)g.strokeText(t,x,y,max);g.fillStyle=c;g.fillText(t,x,y,max)}
;(async()=>{let title=await logo(),proof=canvas(7*165,3*264)
for(let [idx,[set,name,ids,colors]] of sets.entries())for(let [j,id] of ids.entries()){
let box=idx==6,w=box?455:457,h=box?725:726,x=228,g=canvas(w,h),R=(...a)=>rect(g,...a),rng=seeded(130*idx+j),[dark,mid,gold]=box?starters[j].slice(1):colors
let img=await load(idx==5?'Image_Assets/Character_Sprites/In_Battle_Sprites/Gym_Leader_'+id+'.webp':'Image_Assets/Card_Image_Library/'+(box?'neo1':set)+'/Large/'+(box?'neo1':set)+'-'+id+'.webp')
g.imageSmoothingEnabled=true;g.imageSmoothingQuality='high'
R(0,0,w,h,gradient(g,0,0,w,h,[dark,mid,gold,mid,dark]))
for(let i=0;i<46;i++){
let a=i*Math.PI/23,b=a+.06;g.fillStyle=i%2?'#ffffff26':'#ffffff44';g.beginPath();g.moveTo(x,377);g.lineTo(x+750*Math.cos(a),377+750*Math.sin(a));g.lineTo(x+750*Math.cos(b),377+750*Math.sin(b));g.fill()}
for(let i=0;i<70;i++){let u=rng(w),v=rng(h),r=rng(3.5,.5);g.fillStyle='#fff4daab';g.beginPath();g.ellipse(u,v,r,r,0,0,7);g.fill()}
let y=box?403:389
for(let [r,c] of [[239,'#171e3a'],[234,gold],[229,dark],[218,'#ffedbb'],[214,dark]]){g.beginPath();g.ellipse(x,y,r,r*.76,-.12,0,Math.PI*2);g.fillStyle=c;g.fill()}
g.save();g.beginPath();g.ellipse(x,y,210,158,-.12,0,Math.PI*2);g.clip()
if(idx!=5)g.drawImage(img,72,106,455,307,-23,y-173,502,346)
else {R(0,216,w,374,gradient(g,15,210,415,512,[dark,mid,dark]));text(g,'VS',225,485,224,'#ffffff30',420,'CardEmph')}
g.restore()
if(idx==5){g.imageSmoothingEnabled=false;g.drawImage(img,34,200,388,388);g.imageSmoothingEnabled=true}
g.shadowColor='#0e102a99';g.shadowBlur=8;g.shadowOffsetY=6;g.drawImage(title,38,box?26:34);g.shadowBlur=0;g.shadowOffsetY=0;g.shadowColor='transparent'
g.save();g.translate(228,579);g.rotate(-.075)
g.fillStyle='#10132e';g.beginPath();g.roundRect(-208,-39,416,90,16);g.fill()
R(-191,-32,382,2,gold);R(-191,40,382,2,gold)
text(g,box?starters[j][0]:name,0,27,idx==5?68:idx===4?36:box?40:50,gradient(g,0,-14,0,32,['#fffef2',gold,'#ffffff']),377,'CardEmph')
if(idx<4||box)text(g,'NEO',-112,-29,45,gold,158,'CardEmph',7)
g.restore()
if(idx!=5){let icon=await load('Image_Assets/Icons/Set_Icons/color_icon_'+(box?'neo1':set)+'.png')
g.drawImage(icon,x-21,642,42,42)}
else text(g,id.toUpperCase(),228,671,22,'#fffbe3',328,'CardHeavy',3)
if(box){
for(let i=0;i<4;i++){g.save();g.translate(w/2,h/2);g.rotate(i*Math.PI/2);let a=i%2?h:w,b=i%2?w:h;polygon(g,[[-a/2,-b/2],[a/2,-b/2],[a/2-17,17-b/2],[17-a/2,17-b/2]],['#ffffffcc','#00000055','#ffffff66','#ffffff99'][i]);g.restore()}
}else{
for(let v of [0,h-28]){R(0,v,w,28,gradient(g,0,v,0,v+28,[dark,mid,'#ffedcf',mid,dark]));for(let u=0;u<w;u+=6){R(u,v,2,28,'#00032160');R(u+3,v,1,28,'#ffffffa0')}}
R(0,0,w,h,gradient(g,0,0,w,0,['#000020a0','#ffffff23','#ffffff00','#1c153314','#ffffff00','#ffffff2a','#1210238a']))
}
let f='Image_Assets/Packs/'+set+'_'+'abc'[j]+'.webp';fs.writeFileSync(f,g.canvas.toBuffer('image/webp',92));proof.drawImage(g.canvas,idx*165,j*264,164,261)
}
png(proof,dir+'/packs.png')
})()
