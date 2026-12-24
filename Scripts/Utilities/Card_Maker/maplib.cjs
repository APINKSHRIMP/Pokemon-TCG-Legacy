const fs=require('fs'),path=require('path'),{createCanvas,loadImage}=require('@napi-rs/canvas')
const dir=path.join(require('os').tmpdir(),'card_maker'),root=process.cwd(),source='Image_Assets/Map_Sheets/Image_Sheets/',out='Image_Assets/Map_Objects/',phone='Image_Assets/Map_Maps/'
const put=(name,data)=>{fs.mkdirSync(path.dirname(name),{recursive:true});fs.writeFileSync(name,data)}
const load=p=>loadImage(fs.readFileSync(p)), png=(ctx,name)=>put(name,(ctx.canvas||ctx).toBuffer('image/png'))
const canvas=(w,h)=>{let ctx=createCanvas(w,h).getContext('2d');ctx.imageSmoothingEnabled=false;return ctx}
const seeded=(i=123)=>function rand(a=1,b=0){i=(Math.imul(i,1664525)+1013904223)>>>0;return b+(i/4294967296)*(a-b)}
function polygon(g,arr,color){let yy=arr.map(p=>p[1]),lim=Math.ceil(Math.max(...yy));g.fillStyle=color
 for(let y=Math.floor(Math.min(...yy));y<lim;y++){
  let xs=[]
  for(let j=0;j<arr.length;j++){let [x1,y1]=arr[j],[x2,y2]=arr[(j+1)%arr.length];if(y1>y!==y2>y)xs.push(Math.round(x1+(x2-x1)*(y-y1)/(y2-y1)))}
  xs.sort((a,b)=>a-b)
  for(let j=0;j<xs.length;j+=2)g.fillRect(xs[j],y,xs[j+1]-xs[j]+1,1)
 }}
const rect=(g,x,y,w,h,c)=>{g.fillStyle=c;g.fillRect(Math.round(x),Math.round(y),Math.round(w),Math.round(h))}
function line(g,a,b,c,k=1){let dx=b[0]-a[0],dy=b[1]-a[1],n=Math.ceil(Math.max(Math.abs(dx),Math.abs(dy),1));for(let i=0;i<=n;i++)rect(g,a[0]+(dx*i)/n,a[1]+(dy*i)/n,k,k,c)}
function chain(g,pts,c,k=1){for(let i=1;i<pts.length;i++)line(g,pts[i-1],pts[i],c,k)}
function ring(g,pts,c,k=1){chain(g,pts.concat([pts[0]]),c,k)}
const V=(x,y)=>'Vector2('+x+', '+y+')',prop=(attr)=>Object.entries(attr).map(([k,v])=>k+' = '+v).join('\n'),q=JSON.stringify
class Layer{
 constructor(){this.cells=new Map()}
 put(x,y,u,v,src=0,flip=0){this.cells.set(x+','+y,[x,y,src,u,v,flip]);return this}
 area(x,y,w,h,u,v,src=0,flip=0){for(let b=0;b<h;b++)for(let a=0;a<w;a++)this.put(x+a,y+b,u+(flip&4096?w-1-a:a),v+(flip&8192?h-1-b:b),src,flip);return this}
 fill(x,y,w,h,u,v,m=1,n=1,src=0){for(let b=0;b<h;b++)for(let a=0;a<w;a++)this.put(x+a,y+b,u+a%m,v+b%n,src);return this}
 parse(s){let bytes=Buffer.from(s,'base64');for(let i=2;i<bytes.length;i+=12){let row=Array.from({length:6},(_,k)=>bytes.readInt16LE(i+2*k));this.cells.set(row[0]+','+row[1],row)}return this}
 encoded(){let bytes=Buffer.alloc(2+12*this.cells.size),i=2;for(let row of [...this.cells.values()].sort((a,b)=>a[1]-b[1]||a[0]-b[0]))for(let x of row){bytes.writeInt16LE(x,i);i+=2}return 'PackedByteArray("'+bytes.toString('base64')+'")'}
}
class Scene{
 constructor(map,script=map){this.name=map;this.n=0;this.ext=new Map();this.sub=new Map();this.body=[];this.node(map,'Node2D','',{script:this.resource('Script','Scripts/Map_Scripts/'+script+'.gd')})}
 resource(kind,file){if(!this.ext.has(file)){let id=++this.n+'_'+kind.toLowerCase();this.ext.set(file,['[ext_resource type="'+kind+'" path="res://'+file+'" id="'+id+'"]','ExtResource("'+id+'")'])}return this.ext.get(file)[1]}
 subResource(kind,attrs,id=''){let p=prop(attrs),key=id||kind+p;if(!this.sub.has(key)){id=id||kind+'_'+(++this.n);this.sub.set(key,['[sub_resource type="'+kind+'" id="'+id+'"]\n'+p,'SubResource("'+id+'")'])}return this.sub.get(key)[1]}
 node(name,type,parent='.',attributes={},extra=''){this.body.push('[node name="'+name+'"'+(type?' type="'+type+'"':'')+(parent?' parent="'+parent+'"':'')+extra+']'+(Object.keys(attributes).length?'\n'+prop(attributes):''));return parent==='.'?name:parent+'/'+name}
 layer(name,layer,tile='Celeste_Harbour',z=0,parent='TILE_MAPS',attrs={}){return this.node(name,'TileMapLayer',parent,{...(z?{z_index:z}:{}),tile_map_data:layer.encoded(),tile_set:tile.includes('Resource(')?tile:this.resource('TileSet','Image_Assets/Map_Sheets/Tile_Sets/'+tile+'.tres'),...attrs})}
 picture(name,file,x,y,z=0,parent='TILE_MAPS',extra={}){return this.node(name,'Sprite2D',parent,{...(z?{z_index:z}:{}),position:V(x,y),texture:this.resource('Texture2D',file),centered:'false',...extra})}
 light(x,y,r,strength=1,color='Color(1, 0.73, 0.42, 1)',parent='LIGHTS'){let g=this.subResource('Gradient',{offsets:'PackedFloat32Array(0, 0.42, 1)',colors:'PackedColorArray(1, 1, 1, 1, 1, 1, 1, 0.48, 1, 1, 1, 0)'}),t=this.subResource('GradientTexture2D',{gradient:g,width:128,height:128,fill:1,fill_from:V(.5,.5),fill_to:V(1,.5)});this.node('Lantern'+(++this.n),'PointLight2D',parent,{position:V(x,y),color,energy:strength,texture:t,texture_scale:r/64})}
 box(name,x,y,w,h,parent='Collision',extra={}){let r=this.subResource('RectangleShape2D',{size:V(w,h)});return this.node(name,'CollisionShape2D',parent,{position:V(x,y),shape:r,...extra})}
 door(target,x,y,side='below',w=24,h=9,extra={}){return this.box('DoorArea_'+target,x,y,w,h,'Door Areas',{'metadata/target_scene':q('res://Scenes/Map_Scenes/'+target+'.tscn'),'metadata/spawn_side':q(side),...extra})}
 fish(){this.node('FishingAreas','Area2D','.',{script:this.resource('Script','Scripts/Objects_And_Classes/Fishing/Fishing_Zone.gd')})}
 essentials(x,y){this.node('NPCS','Node2D');this.node('OPPONENTS','Node2D');this.node('Player','','.',{position:V(x,y)},' instance='+this.resource('PackedScene','Scenes/Objects/Player_Object_Scene.tscn'));this.node('Door Areas','Area2D');this.node('UILAYER','CanvasLayer')}
 encode(){return ['[gd_scene format=4]',[...this.ext.values()].map(a=>a[0]).join('\n'),...[...this.sub.values()].map(a=>a[0]),...this.body].join('\n\n')+'\n'}
 save(){put(path.join(dir,this.name+'.tscn'),this.encode())}
}
module.exports={fs,path,dir,root,source,out,phone,put,load,png,canvas,seeded,polygon,rect,line,ring,chain,V,prop,q,Layer,Scene}
