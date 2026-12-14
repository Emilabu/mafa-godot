window.__bake=(()=>{
const crop=(c,ax,ay)=>{const x=c.getContext('2d');const d=x.getImageData(0,0,c.width,c.height).data;let x0=c.width,y0=c.height,x1=-1,y1=-1;for(let y=0;y<c.height;y++)for(let xx=0;xx<c.width;xx++){if(d[(y*c.width+xx)*4+3]>2){if(xx<x0)x0=xx;if(xx>x1)x1=xx;if(y<y0)y0=y;if(y>y1)y1=y;}}
 if(x1<0)return{e:1};const o=document.createElement('canvas');o.width=x1-x0+1;o.height=y1-y0+1;o.getContext('2d').drawImage(c,-x0,-y0);return{png:o.toDataURL('image/png'),ox:x0-ax,oy:y0-ay,w:o.width,h:o.height};};
const frame=(s,BS,fn)=>{const w=104*s,h=102*s,ax=50*s,ay=90*s;const c=document.createElement('canvas');c.width=Math.ceil(w*BS);c.height=Math.ceil(h*BS);const x=c.getContext('2d');x.scale(BS,BS);x.translate(ax,ay);const og=g;g=x;SH=true;FL=0;try{fn();}finally{SH=false;g=og;}return crop(c,ax*BS,ay*BS);};
const BSof=s=>s>1.6?1.55:2.1;
const PH=f=>(f+.5)/8*Math.PI*2, AK=a=>(a+.5)/6;
function animSet(idle){const L=[['s',null,-1,0]];for(let f=0;f<8;f++)L.push(['w'+f,PH(f),-1,0]);for(let a=0;a<6;a++)L.push(['a'+a,null,AK(a),0]);if(idle)for(let i=1;i<6;i++)L.push(['i'+i,null,-1,i]);return L;}
const IDL=new Set(['worm','centi','naga','jelly','imp','turret','ghost','shard','eagle']);
return { monKeys(){return Object.keys(MON);},
 sprites(){DPR=2;const out={};for(const k in SPR){const s=SPR[k];out[k]={png:s.c.toDataURL('image/png'),w:s.w,h:s.h,ax:s.ax,ay:s.ay};}
  const F=fireFrames();out.fire=F.map(c=>c.toDataURL('image/png'));return out;},
 mons(keys){const out={};for(const k of keys){const d=MON[k];const s=d.size||1,BS=BSof(s);const e=mkEnt('mon',0,0);Object.assign(e,{k,def:d,lv:d.lv,awake:true,face:1});
  const fr={};for(const[n,ph,ak,idle]of animSet(IDL.has(d.shape))){now=idle*160+(ph!=null?ph*80:0)+(ak>=0?ak*300:0);fr[n]=frame(s,BS,()=>drawBody(e,ph,ak,false));}
  if(d.dormant){e.awake=false;now=0;fr.d=frame(s,BS,()=>drawBody(e,null,-1,false));}
  out[k]={s,BS,fr};}return out;},
 pets(){const out={};for(const pk of['skel','shinsu'])for(let r=0;r<8;r++){const e=mkEnt('pet',0,0);Object.assign(e,{pk,rank:r,face:1});const s=pk==='shinsu'?1.4:1,BS=BSof(s);const fr={};
  for(const[n,ph,ak,idle]of animSet(pk==='shinsu')){now=idle*160+(ph!=null?ph*80:0);fr[n]=frame(s,BS,()=>drawBody(e,ph,ak,false));}out[pk+r]={s,BS,fr};}return out;},
 npcs(){const out={};for(const id in MAPS)for(const n of MAPS[id].npcs){const key=n.name+'|'+n.role;if(out[key])continue;now=0;out[key]={s:1,BS:1.7,fr:{s:frame(1,2.1,()=>drawBody(n,null,-1,false))}};}return out;},
 player(cls,helm,col){ // body layer with given armor col
  const fake={cls,eq:{armor:null,weapon:null}};if(helm)fake.eq.helmet={id:'x'};const base=playerLook(fake);base.col=col;base.weapon=null;base.wup=0;
  const fr={};const L=animSet(true);for(const[n,ph,ak,idle]of L){now=idle*160+(ph!=null?ph*80:0);fr[n]=frame(1,2.1,()=>drawHuman(0,0,Object.assign({},base,{flip:false,ph,atk:ak,cast:false,flame:false})));}
  for(let i=0;i<6;i++){now=i*160;fr['c'+i]=frame(1,2.1,()=>drawHuman(0,0,Object.assign({},base,{flip:false,ph:null,atk:-1,cast:true,flame:false})));}
  if(cls==='warrior')for(let a=0;a<6;a++){now=0;fr['f'+a]=frame(1,2.1,()=>drawHuman(0,0,Object.assign({},base,{flip:false,ph:null,atk:AK(a),cast:false,flame:true})));}
  return fr;},
 weapon(wt,orb){const base={body:'robe',col:'#888',weapon:wt,orb,wup:0,layer:'weapon'};const fr={};
  for(const[n,ph,ak]of animSet(false)){now=0;fr[n]=frame(1,2.1,()=>drawHuman(0,0,Object.assign({},base,{ph,atk:ak})));}
  fr.c=frame(1,2.1,()=>drawHuman(0,0,Object.assign({},base,{ph:null,atk:-1,cast:true})));return fr;},
 icons(list){const out={};for(const t of list){const c=document.createElement('canvas');c.width=c.height=72;const x=c.getContext('2d');x.font='56px "Noto Color Emoji"';x.textAlign='center';x.textBaseline='middle';x.fillText(t,36,40);out[t]=c.toDataURL('image/png');}return out;},
 iconList(){const s=new Set(['🕯','☾','☀','☠','✦','✕','◀','▶','♪','★','🔨','🪓','🪄','🪭','❔','💰','🧪']);for(const id in ITEMS){if(ITEMS[id].t!=='pot')s.add(icTxt(id));}for(const k in SLOTIC)s.add(SLOTIC[k]);return [...s];},
 portraits(){const out={};for(const cls of['warrior','wizard','taoist']){const c=document.createElement('canvas');drawPortrait(c,cls);out[cls]=c.toDataURL('image/png');}return out;},
 armorCols(){return [...new Set(Object.values(ITEMS).filter(d=>d.slot==='armor').map(d=>d.col))];},
};})();
