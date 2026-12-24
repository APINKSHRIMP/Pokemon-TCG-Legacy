const fs=require('fs'),lib=require('./cardlib.cjs'),{type,types,assets,base,makeArt,heading,ribbon,attacks,lower,canvas,load,dir,put,png,panel,orb,segments,stamp,grad}=lib
// node cardsvs.cjs FROM TO [FOLDER]: draws those VS cards (Pokemon only so far); run it in the project folder
const cards=JSON.parse(fs.readFileSync('Card_Set_Data/vs1.json','utf8')),src=require('./vsrc.json')
let target=process.argv[4]?process.argv[4]+'/':'Image_Assets/Card_Image_Library/vs1/Large/'
function footer(g,c){
 panel(g,26,752,548,39,'#fffcef')
 panel(g,40,751,517,1,'#806233')
 type(g,'Illus. '+c.artist,41,777,15,'CardName','left',200)
 type(g,'P O K É M O N    V S',300,777,15,'CardHeavy','center',145)
 type(g,c.rarity,435,777,14,'CardBold','center',82)
 type(g,c.number+'/141',561,777,17,'CardName','right',74)
}
async function run(){
let a=await assets(),badge=canvas(80,80)
badge.fillStyle='#151c32';badge.beginPath();badge.arc(40,40,38,0,Math.PI*2);badge.fill()
type(badge,'VS',40,57,54,'CardEmph','center',65,'#ffe287')
a.si1=badge.canvas
let from=Number(process.argv[2]),to=Number(process.argv[3]),sheet
for(let c of cards.slice(from-1,to)){
 let n=+c.number
 if((n-from)%16===0)sheet=canvas(600,828)
 try{
 let g=canvas(600,825)
 if(c.supertype==='Pokémon'){
 let id=n===49?'base3-4':src[n],im=await load('Image_Assets/Card_Image_Library/'+id.split('-')[0]+'/Large/'+id+'.webp')
 let t=c.types[0],dark=['Metal','Darkness'].includes(t)
 base(g,a,t,dark?.83:.63)
 if(dark){panel(g,26,28,548,64,'rgba(255,255,255,.6)');panel(g,26,680,548,72,'rgba(255,255,255,.4)')}
 makeArt(g,a,im,[.128*im.width,.14*im.height,.744*im.width,.354*im.height],'Basic')
 heading(g,a,c,'Basic');ribbon(g,a,c);attacks(g,a,c.attacks);lower(g,a,c)
 }else throw Error('trainer')
 footer(g,c)
 const bytes=g.canvas.toBuffer('image/webp',90),im=await require('@napi-rs/canvas').loadImage(bytes)
 if(im.width!==600||im.height!==825)throw Error('dimensions')
 put(target+c.id+'.webp',bytes)
 sheet.drawImage(im,((n-from)%4)*150,Math.floor(((n-from)%16)/4)*207,150,206.25)
 }catch(e){console.log(n,e.message)}
 if((n-from)%16===15||n==to)png(sheet,dir+'/small'+n+'.png')
}
}
run()
