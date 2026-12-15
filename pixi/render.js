// ---------- PixiJS renderer ----------
// Everything is drawn from a few big texture atlases so PixiJS can batch thousands of sprites into a handful of draw calls.
const ES=1.15;
let app=null,ATL=null;const PAGES={},FT=new Map;
let ox=0,oy=0,camX=40,camY=40,camSX=40,camSY=40,camSM=null,frameDt=16;
let RES_MODE=1;try{const r=localStorage.getItem('mafa_res');if(r!==null)RES_MODE=+r;}catch(e){}
const RES_NAMES=['Sharp','Balanced','Fast'];
function resFor(){const d=Math.min(2,window.devicePixelRatio||1);return RES_MODE===0?d:RES_MODE===1?Math.min(d,1.5):1;}
const colNum=new Map;function pcol(c){let v=colNum.get(c);if(v)return v;let r=255,g_=255,b=255,a=1;
 if(c[0]==='#'){let h=c.slice(1);if(h.length===3)h=h.split('').map(x=>x+x).join('');r=parseInt(h.slice(0,2),16);g_=parseInt(h.slice(2,4),16);b=parseInt(h.slice(4,6),16);}
 else{const m=c.match(/[\d.]+/g);r=+m[0];g_=+m[1];b=+m[2];if(m[3]!==undefined)a=+m[3];}
 v=[(r<<16)|(g_<<8)|b,a];colNum.set(c,v);return v;}
function rgbNum(r,g_,b){return((r|0)<<16)|((g_|0)<<8)|(b|0);}

// ---- textures ----
function ftex(key){let t=FT.get(key);if(t!==undefined)return t;const f=ATL.frames[key];if(!f){FT.set(key,null);return null;}
 const pg=PAGES[f[0]+'_'+f[1]];t=new PIXI.Texture({source:pg.source,frame:new PIXI.Rectangle(f[2],f[3],f[4],f[5])});FT.set(key,t);return t;}
// set a sprite to a baked entity frame anchored at the feet
function setEnt(s,key,flip){const f=ATL.frames[key];if(!f)return false;const t=ftex(key);if(s.texture!==t)s.texture=t;s.anchor.set(-f[6]/f[4],-f[7]/f[5]);const k=ES/f[8];s.scale.set(flip?-k:k,k);return true;}
// set a sprite to a tile sprite (baked at 2x)
function setTile(s,k){const m=ATL.spr[k];const t=ftex('T:'+k);if(!t)return false;s.texture=t;s.anchor.set(m[2]/m[0],m[3]/m[1]);s.scale.set(m[0]/t.frame.width,m[1]/t.frame.height);return true;}
function radialTex(){const c=document.createElement('canvas');c.width=c.height=128;const x=c.getContext('2d');const gr=x.createRadialGradient(64,64,0,64,64,64);gr.addColorStop(0,'rgba(255,255,255,1)');gr.addColorStop(1,'rgba(255,255,255,0)');x.fillStyle=gr;x.fillRect(0,0,128,128);return PIXI.Texture.from(c);}
function vgradTex(){const c=document.createElement('canvas');c.width=8;c.height=64;const x=c.getContext('2d');const gr=x.createLinearGradient(0,0,0,64);gr.addColorStop(0,'rgba(255,255,255,0)');gr.addColorStop(1,'rgba(255,255,255,1)');x.fillStyle=gr;x.fillRect(0,0,8,64);return PIXI.Texture.from(c);}
function noiseTex(sz,oct,seed){const c=document.createElement('canvas');c.width=c.height=sz;const x=c.getContext('2d');const id=x.createImageData(sz,sz);
 const N=16;const grid=[];let s=seed;const rnd=()=>{s=(s*16807)%2147483647;return s/2147483647;};for(let i=0;i<N*N;i++)grid.push(rnd());
 const val=(u,v,f)=>{const n=N/f*f;const gx=u*f,gy=v*f;const x0=Math.floor(gx),y0=Math.floor(gy);const fx=gx-x0,fy=gy-y0;const g2=(a,b)=>grid[((b%f+f)%f)*N+((a%f+f)%f)];const sx=fx*fx*(3-2*fx),sy=fy*fy*(3-2*fy);return(g2(x0,y0)*(1-sx)+g2(x0+1,y0)*sx)*(1-sy)+(g2(x0,y0+1)*(1-sx)+g2(x0+1,y0+1)*sx)*sy;};
 for(let j=0;j<sz;j++)for(let i=0;i<sz;i++){let v=0,a=.5,f=4;for(let o=0;o<oct;o++){v+=a*val(i/sz,j/sz,f);a*=.5;f*=2;}const al=Math.max(0,Math.min(1,(v-.42)/.38));const k=(j*sz+i)*4;id.data[k]=id.data[k+1]=id.data[k+2]=255;id.data[k+3]=al*255;}
 x.putImageData(id,0,0);return PIXI.Texture.from(c);}
function rainTex(){const c=document.createElement('canvas');c.width=256;c.height=256;const x=c.getContext('2d');x.strokeStyle='rgba(200,215,240,.55)';x.lineWidth=1.2;for(let i=0;i<70;i++){const px=Math.random()*256,py=Math.random()*256,l=14+Math.random()*16;x.beginPath();x.moveTo(px,py);x.lineTo(px-l*.22,py+l);x.stroke();x.beginPath();x.moveTo(px+256,py);x.lineTo(px+256-l*.22,py+l);x.stroke();x.beginPath();x.moveTo(px,py-256);x.lineTo(px-l*.22,py-256+l);x.stroke();}return PIXI.Texture.from(c);}
function raysTex(){const c=document.createElement('canvas');c.width=512;c.height=512;const x=c.getContext('2d');x.translate(256,256);x.rotate(-0.55);for(let i=0;i<9;i++){const w=20+Math.random()*60,px=-300+i*70+Math.random()*30;const gr=x.createLinearGradient(px,0,px+w,0);gr.addColorStop(0,'rgba(255,240,200,0)');gr.addColorStop(.5,'rgba(255,240,200,.55)');gr.addColorStop(1,'rgba(255,240,200,0)');x.fillStyle=gr;x.fillRect(px,-420,w,840);}
 x.setTransform(1,0,0,1,0,0);x.globalCompositeOperation='destination-in';const fg=x.createLinearGradient(0,0,0,512);fg.addColorStop(0,'rgba(0,0,0,1)');fg.addColorStop(1,'rgba(0,0,0,0)');x.fillStyle=fg;x.fillRect(0,0,512,512);return PIXI.Texture.from(c);}

// ---- pools: reuse display objects every frame instead of creating new ones ----
class Pool{constructor(parent,make){this.p=parent;this.make=make;this.a=[];this.i=0;}
 get(){let o=this.a[this.i];if(!o){o=this.make();this.p.addChild(o);this.a.push(o);}o.visible=true;this.i++;return o;}
 end(){for(let k=this.i;k<this.a.length;k++)this.a[k].visible=false;this.i=0;}}

// ---- scene ----
let world,groundL,shadowL,floorAdd,floorG,floorS,mid,fxN,fxA,fxG,fxGN,labL,labG,ovG,txtL,atmo,fogA,fogB,raysS,rainS,flashG;
let GLOW,VGRAD,pGlowA,pGlowN,pPartA,pPartN,pVgr,pShadow,pItem,pLab,pNum,pFF;
async function initRenderer(){
 app=new PIXI.Application();
 await app.init({canvas:cv,width:innerWidth,height:innerHeight,resolution:resFor(),autoDensity:true,antialias:false,background:'#000000',preference:'webgl',autoStart:false,powerPreference:'high-performance'});
 app.ticker.stop();
 ATL=await (await fetch('art/atlas.json')).json();
 const names=new Set(Object.values(ATL.frames).map(f=>f[0]+'_'+f[1]));
 await Promise.all([...names].map(async n=>{const ext=(n.startsWith('pb')||n.startsWith('pw'))?'png':'webp';PAGES[n]=await PIXI.Assets.load({src:`art/${n}.${ext}`,data:{scaleMode:'linear'}});}));
 await initPlayerArt();
 GLOW=radialTex();VGRAD=vgradTex();
 PIXI.BitmapFont.install({name:'lab',style:{fontFamily:'-apple-system,system-ui,Segoe UI,sans-serif',fontSize:13,fontWeight:'600',fill:'#ffffff',stroke:{color:'#000000',width:3,join:'round'}},chars:[[' ','~'],'·★✦'],resolution:2});
 PIXI.BitmapFont.install({name:'num',style:{fontFamily:'-apple-system,system-ui,Segoe UI,sans-serif',fontSize:15,fontWeight:'800',fill:'#ffffff',stroke:{color:'#000000',width:3.5,join:'round'}},chars:[[' ','~']],resolution:2});
 PIXI.BitmapFont.install({name:'big',style:{fontFamily:'Georgia,serif',fontSize:24,fontWeight:'800',fill:'#ffe7a8',stroke:{color:'#2a1606',width:5,join:'round'}},chars:[[' ','~']],resolution:2});
 world=new PIXI.Container();app.stage.addChild(world);
 groundL=new PIXI.Container();shadowL=new PIXI.Container();floorAdd=new PIXI.Container();floorG=new PIXI.Graphics();floorS=new PIXI.Container();
 mid=new PIXI.Container();mid.sortableChildren=true;
 fxN=new PIXI.Container();fxA=new PIXI.Container();fxG=new PIXI.Graphics();fxG.blendMode='add';fxGN=new PIXI.Graphics();
 labL=new PIXI.Container();labG=new PIXI.Graphics();ovG=new PIXI.Graphics();txtL=new PIXI.Container();
 world.addChild(groundL,shadowL,floorAdd,floorG,floorS,mid,fxN,fxGN,fxA,fxG,ovG,labG,labL,txtL);
 const ent=new PIXI.Container();shadowL.addChild(ent);
 pShadow=new Pool(shadowL,()=>{const s=new PIXI.Sprite();setTile(s,'shadow');s.anchor.set(0);return s;});
 pGlowA=new Pool(fxA,()=>{const s=new PIXI.Sprite(GLOW);s.anchor.set(.5);s.blendMode='add';return s;});
 pGlowN=new Pool(fxN,()=>{const s=new PIXI.Sprite(GLOW);s.anchor.set(.5);return s;});
 pPartA=new Pool(fxA,()=>{const s=new PIXI.Sprite(PIXI.Texture.WHITE);s.anchor.set(.5);s.blendMode='add';return s;});
 pPartN=new Pool(fxN,()=>{const s=new PIXI.Sprite(PIXI.Texture.WHITE);s.anchor.set(.5);return s;});
 pVgr=new Pool(fxA,()=>{const s=new PIXI.Sprite(VGRAD);s.anchor.set(.5,1);s.blendMode='add';return s;});
 pItem=new Pool(floorS,()=>{const s=new PIXI.Sprite();s.anchor.set(.5,.75);return s;});
 pLab=new Pool(labL,()=>{const t=new PIXI.BitmapText({text:'',style:{fontFamily:'lab',fontSize:13}});t.anchor.set(.5,1);return t;});
 pNum=new Pool(txtL,()=>{const t=new PIXI.BitmapText({text:'',style:{fontFamily:'num',fontSize:15}});t.anchor.set(.5,1);return t;});
 atmo=new PIXI.Container();app.stage.addChild(atmo);
 const ft=noiseTex(256,4,7);fogA=new PIXI.TilingSprite({texture:ft,width:innerWidth,height:innerHeight});fogB=new PIXI.TilingSprite({texture:ft,width:innerWidth,height:innerHeight});fogB.tileScale.set(1.7,.85);fogA.tileScale.set(2.6,1.3);
 raysS=new PIXI.Sprite(raysTex());raysS.blendMode='add';rainS=new PIXI.TilingSprite({texture:rainTex(),width:innerWidth,height:innerHeight});flashG=new PIXI.Graphics();
 atmo.addChild(fogA,fogB,raysS,rainS,flashG);
}
function setRes(){if(!app)return;app.renderer.resolution=resFor();app.renderer.resize(innerWidth,innerHeight);}

// ---- player armour tint: baked black and white renders, combined as B + tint·(W − B) ----
let PB=null,PW=null,PTEX=null,PTEX_COL='',PT_SRC=null;
async function initPlayerArt(){const ld=src=>new Promise((res,rej)=>{const i=new Image();i.onload=()=>res(i);i.onerror=rej;i.src=src;});
 const[b,w]=await Promise.all([ld('art/pb_0.png'),ld('art/pw_0.png')]);const cv_=document.createElement('canvas');cv_.width=b.width;cv_.height=b.height;const x=cv_.getContext('2d');
 x.drawImage(b,0,0);PB=x.getImageData(0,0,b.width,b.height);x.clearRect(0,0,b.width,b.height);x.drawImage(w,0,0);PW=x.getImageData(0,0,w.width,w.height);}
function playerTex(col){if(col===PTEX_COL&&PTEX)return PTEX;const[c]=pcol(col);const tr=(c>>16&255)/255,tg=(c>>8&255)/255,tb=(c&255)/255;
 const out=new ImageData(PB.width,PB.height);const B=PB.data,Wd=PW.data,O=out.data;
 for(let i=0;i<B.length;i+=4){O[i]=B[i]+tr*(Wd[i]-B[i]);O[i+1]=B[i+1]+tg*(Wd[i+1]-B[i+1]);O[i+2]=B[i+2]+tb*(Wd[i+2]-B[i+2]);O[i+3]=B[i+3];}
 const c2=document.createElement('canvas');c2.width=out.width;c2.height=out.height;c2.getContext('2d').putImageData(out,0,0);
 if(PT_SRC)PT_SRC.destroy();PT_SRC=PIXI.Texture.from(c2).source;PTEX={};PTEX_COL=col;return PTEX;}
function playerFrame(key){const tex=playerTex(armorCol());let t=PTEX[key];if(t)return t;const f=ATL.frames[key];if(!f)return null;t=new PIXI.Texture({source:PT_SRC,frame:new PIXI.Rectangle(f[2],f[3],f[4],f[5])});PTEX[key]=t;return t;}
function armorCol(){const a=P&&P.eq.armor;if(a&&ITEMS[a.id].col)return ITEMS[a.id].col;return P&&P.cls==='warrior'?'#6a5a48':P&&P.cls==='wizard'?'#3a3a7a':'#d8d0b8';}

// ---- ground chunks (static, built once) and tall tiles (persistent sprites, depth sorted with entities) ----
const CH=16;let chunks=new Map,chMap=null,tallAt=new Map,trees=[],torches=[],crystals=[],faded=new Set;
const GRASSY=t=>t===GRASS||t===TREE||t===WILLOW;const BLOCKY=t=>t===WALL||t===HOUSE||t===ROCK||t===PILLAR;
const NB4=[[0,-1],[1,0],[0,1],[-1,0]];
function tAt(m,x,y){return x<0||y<0||x>=m.w||y>=m.h?-1:m.t[y*m.w+x];}
function groundKey(m,t,v){if(GRASSY(t))return'g'+v;if(t===ROAD)return'r'+(v&3);if(t===WATER)return'w'+(v&3);if(t===STONE||t===WALL||t===HOUSE)return's'+(v&3);if(t===CAVE||t===ROCK)return'c'+(v&3);if(t===TFLOOR||t===PILLAR)return't'+(v&3);return m.id==='over'?'r0':m.id==='mine'?'c0':'t0';}
function isCrystal(m,x,y,v){return m.crystal?(v===5||v===2):(v===5&&(x*5+y*3)%11===0);}
function buildChunk(m,cx,cy){const ch={g:new PIXI.Container(),sh:new PIXI.Container(),tall:[],tr:[],to:[],cr:[]};
 const add=(cont,k,x,y,a)=>{const s=new PIXI.Sprite();if(!setTile(s,k))return null;s.position.set(x,y);if(a!==undefined)s.alpha=a;cont.addChild(s);return s;};
 for(let y=cy*CH;y<Math.min(m.h,cy*CH+CH);y++)for(let x=cx*CH;x<Math.min(m.w,cx*CH+CH);x++){const i=y*m.w+x,t=m.t[i],v=m.v[i];const[sx,sy]=iso(x,y);
  add(ch.g,groundKey(m,t,v),sx,sy);
  if(!(BLOCKY(t)||t===TREE||t===WILLOW))for(let k=0;k<4;k++){const n=tAt(m,x+NB4[k][0],y+NB4[k][1]);if(n<0)continue;
   if((t===ROAD||t===STONE||(t===PORTAL&&m.id==='over'))&&GRASSY(n))add(ch.g,'fg'+k,sx,sy);else if(t===WATER){if(n!==WATER)add(ch.g,'ff'+k,sx,sy);}else if(BLOCKY(n))add(ch.g,'fa'+k,sx,sy);}
  if(!TALL[t])continue;
  // shadows
  if(t===TREE||t===WILLOW){const s=add(ch.sh,'shadow',sx-20,sy-8,.6);if(s){s.anchor.set(0);s.width=70;s.height=24;}}
  else if(t===HOUSE){if(tAt(m,x+1,y)!==HOUSE&&tAt(m,x,y+1)!==HOUSE){const[hx,hy]=iso(x-1,y-1);const s=add(ch.sh,'shadow',hx-90,hy-20,.55);if(s){s.anchor.set(0);s.width=250;s.height=110;}}}
  else{const gq=new PIXI.Graphics();gq.poly([sx+32,sy,sx,sy+16,sx+16,sy+24,sx+48,sy+8]).fill({color:0,alpha:.2});ch.sh.addChild(gq);}
  // the tall sprite itself
  let key;let px=sx,py=sy;
  if(t===HOUSE){if(tAt(m,x+1,y)===HOUSE||tAt(m,x,y+1)===HOUSE)continue;key='house';[px,py]=iso(x-1,y-1);}
  else if(t===TREE||t===WILLOW)key=t===WILLOW?'willow':(m.id==='over'&&(x*7+y*13)%5===0?'pine'+(v&1):'tree'+(v%6));
  else if(t===WALL)key='wall'+(v&1);else if(t===ROCK)key=isCrystal(m,x,y,v)?'rock5':'rock'+(v%5);else if(t===PILLAR)key='pil'+(v&3);
  const s=new PIXI.Sprite();if(!setTile(s,key))continue;s.position.set(px,py);s.zIndex=x+y;s._house=t===HOUSE;s._i=i;mid.addChild(s);ch.tall.push(s);tallAt.set(i,s);
  if(t===TREE||t===WILLOW){s._ph=(x*1.7+y*.9);ch.tr.push(s);}
  if(t===ROCK&&isCrystal(m,x,y,v)){const gs=new PIXI.Sprite(GLOW);gs.anchor.set(.5);gs.blendMode='add';gs.tint=0x5abeff;gs.width=gs.height=44;gs.position.set(sx,sy-50);gs.zIndex=x+y+.004;gs._ph=x;mid.addChild(gs);ch.tall.push(gs);ch.cr.push(gs);}
  if((t===ROCK||t===PILLAR)&&(x*73+y*151)%13===0&&v!==5){let fx=null;const a=tAt(m,x,y+1),b=tAt(m,x+1,y);if(a>=0&&!SOLID[a])fx=sx-16;else if(b>=0&&!SOLID[b])fx=sx+16;
   if(fx!==null){const fy=sy-30;const st=new PIXI.Graphics();st.moveTo(fx,fy+12).lineTo(fx,fy+2).stroke({width:3,color:0x3a2a1a});st.rect(fx-3,fy,6,3).fill(0x2a1e14);st.zIndex=x+y+.003;mid.addChild(st);ch.tall.push(st);
    const fl=new PIXI.Sprite(ftex('FIRE:0'));fl.blendMode='add';fl.position.set(fx-13,fy-21);fl.width=26;fl.height=23;fl.zIndex=x+y+.005;fl._x=x;fl._y=y;fl._fx=fx;mid.addChild(fl);ch.tall.push(fl);ch.to.push(fl);}}
 }
 groundL.addChild(ch.g);shadowL.addChildAt(ch.sh,0);return ch;}
function dropChunk(ch,m){ch.g.destroy({children:true});ch.sh.destroy({children:true});for(const s of ch.tall){if(s._i!==undefined&&tallAt.get(s._i)===s)tallAt.delete(s._i);faded.delete(s);if(s.parent)s.parent.removeChild(s);s.destroy();}}
function resetScene(){for(const ch of chunks.values())dropChunk(ch);chunks=new Map;tallAt=new Map;faded=new Set;for(const v of views.values())v.c.destroy({children:true});views=new Map;for(const f of fireS.values())f.destroy();fireS=new Map;}
function updChunks(m,x0,y0,x1,y1){if(chMap!==m.id){resetScene();chMap=m.id;prepMap(m);}
 const need=new Set;for(let cy=Math.floor(y0/CH);cy<=Math.floor(y1/CH);cy++)for(let cx=Math.floor(x0/CH);cx<=Math.floor(x1/CH);cx++){
  const[c0x,c0y]=iso(cx*CH,cy*CH);const sx=c0x+ox,sy=c0y+oy;if(sy>H+40||sy+CH*32<-40||sx-CH*32>W+80||sx+CH*32<-80)continue;
  const k=cy*1000+cx;need.add(k);if(!chunks.has(k))chunks.set(k,buildChunk(m,cx,cy));}
 for(const[k,ch]of chunks)if(!need.has(k)){dropChunk(ch,m);chunks.delete(k);}
 trees=[];torches=[];crystals=[];for(const ch of chunks.values()){trees.push(...ch.tr);torches.push(...ch.to);crystals.push(...ch.cr);}}
let waterT=[],staticL=[],smokeH=[];
function prepMap(m){waterT=[];staticL=[];smokeH=[];for(let y=0;y<m.h;y++)for(let x=0;x<m.w;x++){const i=y*m.w+x,t=m.t[i],v=m.v[i];const[sx,sy]=iso(x,y);
 if(t===WATER)waterT.push([x,y]);else if(t===HOUSE){if(tAt(m,x+1,y)!==HOUSE&&tAt(m,x,y+1)!==HOUSE){const[hx,hy]=iso(x-1,y-1);staticL.push({x:hx,y:hy+12,r:70,warm:1});if(x===45)smokeH.push([x,y]);}}
 else if(t===ROCK||t===PILLAR){if(t===ROCK&&isCrystal(m,x,y,v))staticL.push({x:sx,y:sy-44,r:80,blue:1});if((x*73+y*151)%13===0&&v!==5){const a=tAt(m,x,y+1),b=tAt(m,x+1,y);let fx=null;if(a>=0&&!SOLID[a])fx=sx-16;else if(b>=0&&!SOLID[b])fx=sx+16;if(fx!==null)staticL.push({x:fx,y:sy-24,r:120,warm:1});}}}}
function refade(){const s=new Set;if(P&&state==='play'){for(let d=1;d<=4;d++)for(let e=-3;e<=3;e++){const r=P.x+P.y+d,df=P.x-P.y+e;if((r+df)&1)continue;const x=(r+df)/2,y=(r-df)/2;const sp=tallAt.get(y*curMap().w+x);if(!sp||sp._house)continue;const m=curMap();const t=m.t[y*m.w+x];const big=t===PILLAR||t===ROCK||t===WALL;if(d<=(big?4:3)&&Math.abs(e)<=(big?3:2))s.add(sp);}
}
 for(const sp of faded)if(!s.has(sp))sp.alpha=1;for(const sp of s)sp.alpha=.42;faded=s;}

// ---- entities ----
let views=new Map,fireS=new Map;const IDLE_SH=new Set(['worm','centi','naga','jelly','imp','turret','ghost','shard','eagle']);
function bodyKey(e,a){if(e.kind==='player')return`P:${e.cls}:${e.eq.helmet?1:0}:${a}`;if(e.kind==='mon'){if(e.def.dormant&&!e.awake)return`M:${e.k}:d`;return`M:${e.k}:${a}`;}if(e.kind==='pet')return`T:${e.pk}${e.rank||0}:${a}`;return`N:${e.name}|${e.role}:s`;}
function weaponVar(e){const w=e.eq.weapon;if(!w)return'';const wt=ITEMS[w.id].wt||'sword';return wt==='staff'&&e.cls==='taoist'?'staffg':wt;}
function mkView(e){const c=new PIXI.Container();const b=new PIXI.Sprite();const fl=new PIXI.Sprite();fl.blendMode='add';fl.alpha=.55;fl.visible=false;c.addChild(b,fl);const v={c,b,fl,e};
 if(e.kind==='player'){v.wg=new PIXI.Container();for(let i=0;i<4;i++){const s=new PIXI.Sprite();s.blendMode='add';s.alpha=.45;v.wg.addChild(s);}v.w=new PIXI.Sprite();c.addChild(v.wg,v.w);}
 mid.addChild(c);return v;}
function setPlayerSpr(s,key,flip){const f=ATL.frames[key];if(!f)return false;const t=playerFrame(key);if(!t)return false;s.texture=t;s.anchor.set(-f[6]/f[4],-f[7]/f[5]);const k=ES/f[8];s.scale.set(flip?-k:k,k);return true;}
function updView(v,x,y){const e=v.e;const mv=moving(e);const akt=now-e.atkT;const ak=akt<300?akt/300:-1;const frame=mv?Math.floor(now/75/(Math.PI*2)*8)%8:-1;const akq=ak>=0?Math.min(5,Math.floor(ak*6)):-1;
 const cast=e.kind==='player'&&now-e.castT<350;const idleOk=!mv&&akq<0&&(e.kind==='player'||e.pk==='shinsu'||(e.kind==='mon'&&IDLE_SH.has(e.def.shape)));const idle=idleOk?Math.floor(now/160)%6:0;
 let a,wa;if(akq>=0){a=(e.kind==='player'&&e.flame>now&&e.cls==='warrior'?'f':'a')+akq;wa='a'+akq;}else if(frame>=0){a='w'+frame;wa=a;}else if(cast){a='c'+idle;wa='c';}else if(idle>0){a='i'+idle;wa='s';}else{a='s';wa='s';}
 const flip=e.face<0;v.c.position.set(x,y);v.c.zIndex=(e._rx+e._ry)+.01;
 if(e.dead){const k=Math.min(1,(now-e.deadT)/250);v.c.alpha=Math.max(0,1-(now-e.deadT)/1600);const key=bodyKey(e,'s');(e.kind==='player'?setPlayerSpr:setEnt)(v.b,key,flip);v.b.rotation=(flip?-1:1)*1.35*k;v.fl.visible=false;if(v.w)v.w.visible=v.wg.visible=false;return;}
 v.b.rotation=0;v.c.alpha=e.kind==='player'&&e.buffs.hide>now?.35:1;
 const set=e.kind==='player'?setPlayerSpr:setEnt;if(!set(v.b,bodyKey(e,a),flip))set(v.b,bodyKey(e,'s'),flip);
 const fl=now-e.hitT<120;v.fl.visible=fl;if(fl){v.fl.texture=v.b.texture;v.fl.anchor.copyFrom(v.b.anchor);v.fl.scale.copyFrom(v.b.scale);}
 if(v.w){const wv=weaponVar(e);v.w.visible=!!wv;v.wg.visible=false;if(wv){if(!setEnt(v.w,`W:${wv}:${wa}`,flip))setEnt(v.w,`W:${wv}:s`,flip);
   const up=e.eq.weapon.up||0;const flame=e.flame>now;if(flame||up>=4){v.wg.visible=true;const col=flame?0xff6a00:up>=6?0xc070ff:0x6ab8ff;const r=flame?2.5:1+up*.25;const o=[[r,0],[-r,0],[0,r],[0,-r]];v.wg.children.forEach((s,i)=>{s.texture=v.w.texture;s.anchor.copyFrom(v.w.anchor);s.scale.copyFrom(v.w.scale);s.position.set(o[i][0],o[i][1]);s.tint=col;});}}}}
function updEnts(m,vis){const seen=new Set;for(const e of vis){seen.add(e.id);let v=views.get(e.id);if(!v){v=mkView(e);views.set(e.id,v);}const[sx,sy]=iso(e._rx,e._ry);updView(v,sx,sy);}
 for(const[id,v]of views)if(!seen.has(id)){v.c.destroy({children:true});views.delete(id);}
 const fs=new Set;for(const f of m.fires){const k=f.y*m.w+f.x;fs.add(k);let s=fireS.get(k);if(!s){s=new PIXI.Sprite();s.blendMode='add';const[sx,sy]=iso(f.x,f.y);s.position.set(sx-36,sy-48);s.zIndex=f.x+f.y+.02;mid.addChild(s);fireS.set(k,s);}
  s.texture=ftex('FIRE:'+(Math.floor(now/62+f.x*3+f.y*5)%8));s.width=72;s.height=64;}
 for(const[k,s]of fireS)if(!fs.has(k)){s.destroy();fireS.delete(k);}}

// ---- per-frame helpers ----
function glowA(x,y,r,col,a,ry){if(r<=0||a<=0)return;const s=pGlowA.get();s.position.set(x,y);s.width=r*2;s.height=(ry||r)*2;s.tint=col;s.alpha=Math.min(1,a);}
function glowN(x,y,r,col,a,ry){const s=pGlowN.get();s.position.set(x,y);s.width=r*2;s.height=(ry||r)*2;s.tint=col;s.alpha=Math.min(1,a);}
function vgr(x,y,w,h,col,a){const s=pVgr.get();s.position.set(x,y);s.width=w;s.height=h;s.tint=col;s.alpha=Math.max(0,Math.min(1,a));}
function ellPath(gr,cx,cy,rx,ry,a0,a1,n){n=n||24;for(let i=0;i<=n;i++){const a=a0+(a1-a0)*i/n;const px=cx+Math.cos(a)*rx,py=cy+Math.sin(a)*ry;if(i===0)gr.moveTo(px,py);else gr.lineTo(px,py);}}
function label(x,y,txt,col,font){const t=pLab.get();if(t.text!==txt)t.text=txt;t.tint=col;t.position.set(x,y);t.alpha=1;}
function onScr(x,y,p){return x+ox>-p&&x+ox<W+p&&y+oy>-p&&y+oy<H+p;}

// ---- floor: water, portals, items, rings ----
function drawFloor(m){floorG.clear();
 for(const[x,y]of waterT){const[sx,sy]=iso(x,y);if(!onScr(sx,sy,40))continue;const s=Math.sin(now/700+x*1.3+y*.7);floorG.moveTo(sx-14+s*5,sy-2+s).lineTo(sx-6+s*5,sy-3.5+s).lineTo(sx+2+s*5,sy-2+s).stroke({width:1.2,color:0x6eb4dc,alpha:.1+.09*s});
  if(((x*31+y*17+(now/400|0))%23)===0)floorG.rect(sx+(x%5)*4-8,sy-3,2,1.5).fill({color:0xffffff,alpha:.7});}
 for(const p of m.portals){const[sx,sy]=iso(p.x,p.y);if(!onScr(sx,sy,120))continue;const a=now/400;glowA(sx,sy,34,0xdcaaff,.65,17);
  for(let k=0;k<3;k++){const dir=k%2?1:-1;ellPath(floorG,sx,sy-k*6,24-k*6+Math.sin(a+k)*2,12-k*3,a*dir,a*dir+Math.PI*1.4,20);floorG.stroke({width:2.5,color:rgbNum(200-k*30,130+k*25,255),alpha:.7-k*.15});}
  vgr(sx,sy,20,70,0xc896ff,.35);label(sx,sy-30,p.label,0xecdcff);if(R()<.15)emit(p.x+(R()-.5)*.6,p.y+(R()-.5)*.6,4,1,['#d8b0ff','#ffffff'],{sp:.1,up:50,g:-10,life:1100,sz:1.8});}
 for(const it of m.items){const[sx,sy]=iso(it.x,it.y);if(!onScr(sx,sy,40))continue;
  if(it.gold){for(let k=0;k<Math.min(5,1+(it.gold/40|0));k++)floorG.ellipse(sx-6+k*3,sy-2-k*1.5,5,2.5).fill(k%2?0xe8c040:0xffd860);continue;}
  const id=it.inst?it.inst.id:it.id;const d=ITEMS[id];if(d.tier>=2){const p=.5+.5*Math.sin(now/250);glowA(sx,sy-4,18,pcol(TCOL[d.tier])[0],.45+p*.4);if(R()<.04)emit(it.x+(R()-.5)*.3,it.y+(R()-.5)*.3,8,1,TCOL[d.tier],{sp:.05,up:30,g:0,life:700,sz:2});}
  if(d.t==='pot'){floorG.rect(sx-4,sy-12,8,10).fill(pcol(d.c||'#d33')[0]);floorG.rect(sx-2,sy-15,4,3).fill(0xc9b48a);continue;}
  const s=pItem.get();const t=ftex('I:'+icTxt(id))||ftex('I:❔');if(t){s.texture=t;s.width=20;s.height=20;s.position.set(sx,sy);}
  if(d.tier>=2)label(sx,sy-14,d.n,pcol(TCOL[d.tier])[0]);}
 if(P&&P.focus&&!P.focus.dead){const[x,y]=rpos(P.focus);const[sx,sy]=iso(x,y);const s=(P.focus.def.size||1)*ES;const off=-now/400;for(let i=0;i<18;i++){const a0=off+i/18*Math.PI*2;ellPath(floorG,sx,sy,20*s,9*s,a0,a0+Math.PI*2/18*.6,3);floorG.stroke({width:2,color:0xff503c,alpha:.9});}}
 if(P&&P.dest&&!P.attacking){const[sx,sy]=iso(P.dest.x,P.dest.y);floorG.ellipse(sx,sy,12,6).stroke({width:1.5,color:0xffffff,alpha:.3});}}

// ---- particles ----
function drawPartsAll(){for(const p of parts){const k=(now-p.t0)/p.life;const[sx,sy]=iso(p.x,p.y);const y=sy-p.z;if(!onScr(sx,y,20))continue;
 let a=p.ff?(.55+.45*Math.sin(now/180+p.t0))*Math.min(1,(1-k)*4):p.mote?Math.sin(k*Math.PI)*.8:1-k;if(a<=0)continue;const s=p.shrink===false?p.sz:p.sz*(1-k*.6);const[c,ca]=pcol(p.col);
 if(p.ff)glowA(sx,y,s*3,c,ca*a*.5);const q=(p.add===false?pPartN:pPartA).get();q.position.set(sx,y);q.width=q.height=s;q.tint=c;q.alpha=ca*a;}}

// ---- spell effects ----
function drawFx(m){const g2=fxG;g2.clear();fxGN.clear();
 for(const ef of effects){if(!ef._s){ef._s=1;if(ef.type==='flamehit')addShake(ef.dur>=800?9:3);else if(ef.type==='ring'&&ef.big)addShake(6);}const k=(now-ef.t0)/ef.dur;if(k<0)continue;let ex=ef.x,ey=ef.y;if(ef.e)[ex,ey]=rpos(ef.e);const[sx,sy]=iso(ex||0,ey||0);const a=1-k;
  switch(ef.type){
  case'bolt':{if(!ef.pts){ef.pts=[];let x=(R()-.5)*40,y=-340;ef.pts.push([x,y]);while(y<-24){y+=26;x+=(R()-.5)*26;ef.pts.push([x,y]);}ef.pts.push([0,-20]);}
   for(const[w,c,al]of[[12,0x78a0ff,.35],[5,0xb4d2ff,.8],[1.8,0xffffff,1]]){ef.pts.forEach((p,i)=>i?g2.lineTo(sx+p[0],sy+p[1]):g2.moveTo(sx+p[0],sy+p[1]));g2.stroke({width:w,color:c,alpha:a*al});}
   glowA(sx,sy-14,60*(1-k*.5),0xaac8ff,a*.7);break;}
  case'burst':glowA(sx,sy-18,14+k*30,pcol(ef.col)[0],.8);glowA(sx,sy-18,8+k*10,0xffffdc,a);break;
  case'flamehit':glowA(sx,sy-20,20+k*40,0xff781e,a*.9);for(let j=0;j<8;j++){const an=j/8*Math.PI*2;glowA(sx+Math.cos(an)*k*34,sy-20+Math.sin(an)*k*17,9*(1-k)+4,j%2?0xff6e14:0xffdc50,a);}break;
  case'heal':vgr(sx,sy,32,70,0x8cffaa,a*.35);break;
  case'halfmoon':for(const[w,c,al]of[[10,0x78b4ff,.4],[3,0xe6f5ff,.9]]){ellPath(g2,sx,sy-14,38+k*12,19+k*6,Math.PI*(.85+k),Math.PI*(2.45+k),24);g2.stroke({width:w,color:c,alpha:a*al});}break;
  case'thrust':{const[tx,ty]=iso(ef.x+ef.dx*2,ef.y+ef.dy*2);for(const[w,c,al]of[[9,0x78c8ff,.4],[2.5,0xf0faff,1]]){g2.moveTo(sx,sy-24).lineTo(tx,ty-24).stroke({width:w,color:c,alpha:a*al});}break;}
  case'ring':{const bm=ef.big?2:1;const[c,ca]=pcol(ef.col);ellPath(g2,sx,sy,(20+k*95)*bm,(10+k*48)*bm,0,Math.PI*2,48);g2.stroke({width:5,color:c,alpha:ca*a});ellPath(g2,sx,sy,(20+k*95)*bm,(10+k*48)*bm,0,Math.PI*2,48);g2.stroke({width:1.5,color:0xffffff,alpha:a});break;}
  case'ice':glowA(sx,sy,TW*1.7,0x8cd2ff,a*.45,TW*.85);for(let j=0;j<16;j++){const x=sx+((j*37)%110)-55,y=sy-150+((k*170+j*53)%160);g2.poly([x,y-10,x+3,y,x,y+4,x-3,y]).fill({color:0xdcf5ff,alpha:1-k*.6});}break;
  case'tele':vgr(sx,sy,32*(1-k*.5),130,0xdcbeff,a*.85);break;
  case'summon':{ellPath(g2,sx,sy,34,17,0,Math.PI*2,32);g2.stroke({width:2,color:0xa078ff,alpha:a});ellPath(g2,sx,sy,26,13,0,Math.PI*2,32);g2.stroke({width:2,color:0xa078ff,alpha:a});for(let j=0;j<5;j++){const a1=j/5*Math.PI*2+k*4,a2=(j+2)/5*Math.PI*2+k*4;g2.moveTo(sx+Math.cos(a1)*26,sy+Math.sin(a1)*13).lineTo(sx+Math.cos(a2)*26,sy+Math.sin(a2)*13);}g2.stroke({width:2,color:0xa078ff,alpha:a});glowA(sx,sy-10,40,0x8c5aff,a*.5);break;}
  case'lvl':{vgr(sx,sy,44,170,0xffdc78,a*.8);const t=pNum.get();if(t.text!=='LEVEL UP')t.text='LEVEL UP';t.tint=0xffe7a8;t.alpha=a;t.scale.set(1.5);t.position.set(sx,sy-90-k*30);break;}
  case'chain':{const pp=ef.pts.map(q=>{const[x,y]=iso(q[0],q[1]);return[x,y-24];});const seg=()=>{for(let i=0;i<pp.length-1;i++){const[x1,y1]=pp[i],[x2,y2]=pp[i+1];if(i===0)g2.moveTo(x1,y1);for(let q=1;q<=6;q++){const t=q/6;const jx=q<6?Math.sin(i*7+q*13+(now/40|0))*9:0,jy=q<6?Math.cos(i*5+q*11+(now/40|0))*7:0;g2.lineTo(x1+(x2-x1)*t+jx,y1+(y2-y1)*t+jy);}}};
   for(const[w,c,al]of[[9,0x78a0ff,.35],[3.5,0xbed7ff,.85],[1.4,0xffffff,1]]){seg();g2.stroke({width:w,color:c,alpha:a*al});}for(let i=1;i<pp.length;i++)glowA(pp[i][0],pp[i][1],26*a,0xaac8ff,a*.6);break;}
  case'meteor':{const q=Math.min(1,k/.88);const mx=sx-180*(1-q),my=sy-300*(1-q);const big=ef.big;for(let j=big?5:4;j>0;j--)glowA(mx-j*(big?9:8),my-j*(big?15:13),(big?16-j*2:10-j*1.5),0xff6414,(big?.5:.45)-j*.08);glowA(mx,my,big?30:16,0xff8c28,big?.9:.85);glowA(mx,my,big?10:6,0xfffac8,1);
   if(big){ellPath(g2,sx,sy,TW*2.9,TH*2.9,0,Math.PI*2,40);g2.stroke({width:2,color:0xff5028,alpha:.7*a});}break;}
  case'breath':{const[tx,ty]=iso(ef.x,ef.y);for(let j=0;j<7;j++){const q=j/7;glowA(sx+(tx-sx)*(q+k*.3),sy-26+(ty-sy+26)*(q+k*.3),8+j*3,j%2?0xff821e:0xffdc50,a);}break;}
  }}
 for(const pr of projs){const[sx,sy0]=iso(pr.x,pr.y);const sy=sy0-24;if(pr.kind==='tali'){glowA(sx,sy,16,0xffdc5a,.5);const an=now/60;const c=Math.cos(an),s=Math.sin(an);const pts=[[-4,-6],[4,-6],[4,6],[-4,6]].flatMap(([x,y])=>[sx+x*c-y*s,sy+x*s+y*c]);fxGN.poly(pts).fill(0xffe46a);}
  else{glowA(sx,sy,pr.kind==='spear'?13:22,pcol(pr.col)[0],.85);glowA(sx,sy,8,0xfffadc,1);}}
 for(const st of (m.storms||[])){const[sx,sy]=iso(st.x,st.y);const left=(st.until-now)/(st.dur||6500);const pl=.5+.5*Math.sin(now/120);const kind=st.kind||'';const cc=kind==='bolt'?0x78b4ff:kind==='ice'?0xaae1ff:0xff5a1e;const al=(.35+pl*.25)*Math.min(1,left*3);
  if(st.sq){const q=st.r+.5;g2.poly([sx,sy-q*TH,sx+q*TW,sy,sx,sy+q*TH,sx-q*TW,sy]).stroke({width:3,color:cc,alpha:al});}else{ellPath(g2,sx,sy,st.r*TW*.72,st.r*TH*.72,0,Math.PI*2,48);g2.stroke({width:3,color:cc,alpha:al});}
  if(kind==='ice'){const q=st.r+.5;for(let j=0;j<60;j++){const u=((j*.618)%1)*2-1,v=((j*.377+.13)%1)*2-1;const px=sx+(u-v)*q*TW/2,py=sy+(u+v)*q*TH/2;const fall=(now*.35+j*47)%160;const yy=py-160+fall;g2.poly([px,yy-9,px+2.5,yy,px,yy+3,px-2.5,yy]).fill({color:0xe1f5ff,alpha:.85*Math.min(1,fall/40)*Math.min(1,left*3)});}}
  glowA(sx,sy,st.r*TW*.75,kind==='bolt'?0x5a96ff:kind==='ice'?0x8cd2ff:0xff4614,.18*Math.min(1,left*3),st.r*TW*.375);}}

// ---- labels, HP bars, status overlays, damage numbers ----
function drawLabels(vis){labG.clear();ovG.clear();
 for(const e of vis){if(e.dead)continue;const[sx,sy]=iso(e._rx,e._ry);const s=e.kind==='mon'?(e.def.size||1):e.kind==='pet'&&e.pk==='shinsu'?1.4:1;const y=sy-62*s*ES;
  if(e.kind==='npc'){label(sx,y,e.name,0xffe066);continue;}
  if(e.kind==='player'){label(sx,y,e.name,0xffffff);drawStatus(e,sx,sy,s);continue;}
  if(e.kind==='pet')label(sx,y,`${e.name} ★${e.rank||0}`,0x8fc4ff);
  const show=e.kind==='pet'||(P&&P.focus===e)||now-e.hitT<4000||(e.def&&e.def.boss);
  if(show){const w=34*Math.min(1.6,s);labG.rect(sx-w/2-1,y+4,w+2,5).fill({color:0,alpha:.7});labG.rect(sx-w/2,y+5,w*Math.max(0,Math.min(1,e.hp/e.maxHp)),3).fill(e.kind==='pet'?0x4a9aff:0xe02a20);}
  if(e.kind==='mon'&&P&&P.focus===e)label(sx,y-4,e.def.n,e.def.boss?0xff8070:0xffe7a8);
  if(e.kind==='mon')drawStatus(e,sx,sy,s);}
 for(const t of texts){const k=(now-t.t0)/1000;const[sx,sy]=iso(t.x,t.y);const n=pNum.get();if(n.text!==t.txt)n.text=t.txt;n.scale.set(1);n.tint=pcol(t.col)[0];n.alpha=1-k*k;n.position.set(sx,sy-56*t.h*ES-k*34+14);}}
function drawStatus(e,sx,sy,s){const E=ES;
 if(e.kind==='player'){if(e.buffs.shield>now){const p=.5+.5*Math.sin(now/180);glowA(sx,sy-22*E,24*E,0xffd973,.28+p*.12,33*E);ovG.ellipse(sx,sy-22*E,22*E,31*E).stroke({width:2,color:0xffc74d,alpha:.35+p*.2});}
  if(e.buffs.blessed>now)ovG.ellipse(sx,sy,19*E,8*E).stroke({width:1.5,color:0x8cc7ff,alpha:.5});
  if(now-e.castT<600){const k=(now-e.castT)/600;const c={warrior:0xffa050,wizard:0x78c0ff,taoist:0xffdc64}[e.cls];ovG.ellipse(sx,sy,22*E,11*E).stroke({width:1.5,color:c,alpha:(1-k)*.8});ovG.ellipse(sx,sy,16*E,8*E).stroke({width:1.5,color:c,alpha:(1-k)*.8});}}
 else{if(e.para>now)for(let k=0;k<3;k++)ovG.circle(sx+(-10+k*10)*E,sy+(-46*s+Math.sin(now/120+k)*3)*E,2.2*E).fill(0xd6a0ff);
  if(e.poison&&e.poison.until>now)for(let k=0;k<3;k++)ovG.circle(sx+(-8+k*8)*E,sy+(-30*s-((now/8+k*30)%30))*E,2.5*E).fill({color:0x5aff5a,alpha:.7});
  if(e.redP>now)ovG.ellipse(sx,sy-18*s*E,16*s*E,22*s*E).fill({color:0xff3d3d,alpha:.18});
  if(e.def.boss)glowA(sx,sy-40*s*E,36*s*E,0xff3db3,.14+.08*Math.sin(now/200));}
 if(e.curse>now)ovG.ellipse(sx,sy,16*s*E,7*s*E).stroke({width:1.5,color:0xc078ff,alpha:.6});}

// ---- frame ----
let nearT=0,nearL=[],nearM=null;
function render(){
 const m=curMap();let cx,cy;
 if(P&&state!=='title'){[cx,cy]=rpos(P);}else{cx=40+Math.cos(now/9000)*7;cy=40+Math.sin(now/9000)*7;}
 if(camSM!==m.id||Math.hypot(cx-camSX,cy-camSY)>4){camSX=cx;camSY=cy;camSM=m.id;}else{const k=1-Math.exp(-frameDt/85);camSX+=(cx-camSX)*k;camSY+=(cy-camSY)*k;}
 camX=camSX;camY=camSY;const[ix,iy]=iso(camSX,camSY);const rs=app.renderer.resolution;ox=Math.round((W/2-ix)*rs)/rs;oy=Math.round((H*.46-iy)*rs)/rs;
 let shx=0,shy=0;if(SHAKE>.2){shx=(R()-.5)*2*SHAKE;shy=(R()-.5)*2*SHAKE;SHAKE*=Math.exp(-frameDt/90);}else SHAKE=0;
 world.position.set(ox+shx,oy+shy);
 const cs=[screenToTileF(0,0),screenToTileF(W,0),screenToTileF(0,H),screenToTileF(W,H)];
 const x0=Math.max(0,Math.floor(Math.min(...cs.map(c=>c[0])))-2),x1=Math.min(m.w-1,Math.ceil(Math.max(...cs.map(c=>c[0])))+4);
 const y0=Math.max(0,Math.floor(Math.min(...cs.map(c=>c[1])))-2),y1=Math.min(m.h-1,Math.ceil(Math.max(...cs.map(c=>c[1])))+4);
 updChunks(m,x0,y0,x1,y1);refade();
 // animated scenery
 const sway=HQ&&m.id==='over';for(const s of trees)s.skew.x=sway?Math.sin(now/1500+s._ph)*.03+Math.sin(now/650+s._ph*2.3)*.012:0;
 for(const f of torches){f.texture=ftex('FIRE:'+(Math.floor(now/62+f._x)%8));f.width=26;f.height=23;if(R()<.05){const left=f._fx<(f._x-f._y)*32;emit(f._x+(left?-.1:.6),f._y+(left?.6:-.1),46,1,['#ffb040','#ff7020'],{sp:.1,up:40,g:-20,life:700,sz:1.6});}}
 for(const c of crystals)c.alpha=.35+.15*Math.sin(now/300+c._ph);
 for(const[hx,hy]of smokeH)if(R()<.06)emit(hx-1.6,hy-1.2,118,1,'rgba(150,145,140,.45)',{sp:.12,up:22,g:-6,life:3200,sz:7,add:false,shrink:false});
 // entities (only those near the camera)
 const ents=[...nearMons(m),...m.npcs,...pets];if(P&&state!=='title'&&!P.dead)ents.push(P);const vis=[];
 for(const e of ents){const[x,y]=rpos(e);e._rx=x;e._ry=y;const[sx,sy]=iso(x,y);if(sx+ox<-140||sx+ox>W+140||sy+oy<-60||sy+oy>H+200)continue;vis.push(e);}
 updEnts(m,vis);
 for(const e of vis){if(e.dead)continue;const s=e.kind==='mon'?(e.def.size||1):e.kind==='pet'&&e.pk==='shinsu'?1.4:1;const[sx,sy]=iso(e._rx,e._ry);const sh=pShadow.get();sh.position.set(sx-19*s*ES,sy-7*s*ES);sh.width=38*s*ES;sh.height=14*s*ES;}
 drawFloor(m);drawPartsAll();drawFx(m);
 // clouds drifting over the land
 const nt=m.dark?1:night();
 if(!m.dark&&HQ){for(let k=0;k<4;k++){const wx=((now/1000*.3+k*31)%120)-20,wy=((k*37+11)%95)-8;const[sx,sy]=iso(wx,wy);if(!onScr(sx,sy,320))continue;glowN(sx,sy,230*1.3,0x00061a,.17*(1-nt),230*.55);}}
 // lighting: ambient tint on the whole world + additive warm/blue light pools
 let tc=[255,255,255];if(m.dark){tc=pcolRGB(m.tint||'#c9b59a');}else if(nt>.005){tc=nt<.4?lerp3([255,255,255],[255,186,140],Math.sin(nt/.4*Math.PI/2)):lerp3([255,186,140],[92,108,186],(nt-.4)/.6);const f=1-nt*.12;tc=tc.map(v=>v*f);}
 const rain=m.id==='over'?RAIN:0;if(rain>0)tc=tc.map((v,i)=>v*(1-rain*[.28,.24,.14][i]));
 world.tint=rgbNum(tc[0],tc[1],tc[2]);
 if(nt>.01){const L=[];for(const l of staticL){if(onScr(l.x,l.y,l.r+40))L.push(l);}
  if(P&&state!=='title'&&!P.dead){const[sx,sy]=iso(P._rx||P.x,P._ry||P.y);L.push({x:sx,y:sy-10,r:(m.dark?2.6:4)*TW*.62,warm:1,soft:1});}
  if(!m.dark){for(const f of m.fires){const[sx,sy]=iso(f.x,f.y);L.push({x:sx,y:sy-8,r:95,warm:1});}for(const n of m.npcs){const[sx,sy]=iso(n.x,n.y);if(onScr(sx,sy,200))L.push({x:sx,y:sy-20,r:130,warm:1});}}
  for(const p of m.portals){const[sx,sy]=iso(p.x,p.y);if(onScr(sx,sy,200))L.push({x:sx,y:sy,r:80,blue:1});}
  for(const l of L){const r=l.r*.9;glowA(l.x,l.y,r,l.blue?0x50aaff:0xff9632,(l.blue?.2:l.soft?.1:.22)*(m.dark?1:nt*1.3));}}
 drawLabels(vis);
 pShadow.end();pGlowA.end();pGlowN.end();pPartA.end();pPartN.end();pVgr.end();pItem.end();pLab.end();pNum.end();
 // atmosphere (screen space)
 const hq=HQ;fogA.visible=fogB.visible=hq;if(hq){const fa=m.dark?.16:.05+nt*.07+rain*.08;const fc=m.dark?rgbNum(tc[0]*.6,tc[1]*.55,tc[2]*.5):nt>.3?0x5a6aa0:0xdde4ea;
  for(const[f,sp,a]of[[fogA,.012,1],[fogB,-.008,.7]]){f.width=W;f.height=H;f.tilePosition.set(-ox*.9+now*sp,-oy*.9+now*sp*.35);f.tint=fc;f.alpha=fa*a;}}
 raysS.visible=hq&&m.id==='over'&&nt<.5&&rain<.5;if(raysS.visible){raysS.width=W*1.4;raysS.height=H*1.2;raysS.position.set(-W*.2+Math.sin(now/9000)*40,-H*.1);raysS.alpha=.16*(1-nt*2)*(1-rain);}
 rainS.visible=rain>.02;if(rainS.visible){rainS.width=W;rainS.height=H;rainS.tilePosition.set(-now*.18,now*.9);rainS.alpha=rain*.8;}
 flashG.clear();if(FLASH>0&&m.id==='over'){flashG.rect(0,0,W,H).fill({color:0xd0dcff,alpha:FLASH*.45});}
 app.renderer.render(app.stage);
}
function nearMons(m){if(now>nearT||nearM!==m.id){nearT=now+200;nearM=m.id;const cx=P&&state==='play'?P.x:camX|0,cy=P&&state==='play'?P.y:camY|0;nearL=m.mons.filter(e=>Math.abs(e.x-cx)<=24&&Math.abs(e.y-cy)<=24);}return nearL;}
function pcolRGB(c){const[n]=pcol(c);return[n>>16&255,n>>8&255,n&255];}
function lerp3(a,b,t){return[a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t];}
// weather + screen shake
let SHAKE=0,RAIN=0,rainUntil=0,nextWeather=120000,FLASH=0,nextThunder=0;
function addShake(v){SHAKE=Math.max(SHAKE,v);}
function updWeather(dt){if(now>nextWeather){nextWeather=now+180000+R()*120000;if(R()<.35)rainUntil=now+70000+R()*60000;}
 const tg=now<rainUntil?1:0;RAIN+=Math.max(-dt/6000,Math.min(dt/6000,tg-RAIN));FLASH=Math.max(0,FLASH-dt/260);
 if(RAIN>.6&&curMapId==='over'&&now>nextThunder){nextThunder=now+7000+R()*14000;FLASH=.55;later(250+R()*900,()=>sfx.roar&&sfx.roar());}}
