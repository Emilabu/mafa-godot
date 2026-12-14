window.__audio=async()=>{
 const sr=22050;const out={};
 const wav=(buf)=>{const d=buf.getChannelData(0);const n=d.length;const ab=new ArrayBuffer(44+n*2);const v=new DataView(ab);const ws=(o,s)=>{for(let i=0;i<s.length;i++)v.setUint8(o+i,s.charCodeAt(i));};
  ws(0,'RIFF');v.setUint32(4,36+n*2,true);ws(8,'WAVE');ws(12,'fmt ');v.setUint32(16,16,true);v.setUint16(20,1,true);v.setUint16(22,1,true);v.setUint32(24,sr,true);v.setUint32(28,sr*2,true);v.setUint16(32,2,true);v.setUint16(34,16,true);ws(36,'data');v.setUint32(40,n*2,true);
  for(let i=0;i<n;i++)v.setInt16(44+i*2,Math.max(-1,Math.min(1,d[i]))*32767,true);let s='';const u=new Uint8Array(ab);for(let i=0;i<u.length;i+=8192)s+=String.fromCharCode.apply(null,u.subarray(i,i+8192));return btoa(s);};
 const render=async(dur,fn)=>{AC=new OfflineAudioContext(1,Math.ceil(sr*dur),sr);fn();const b=await AC.startRendering();return wav(b);};
 for(const k of Object.keys(sfx))out['sfx_'+k]=await render(k==='level'?1.0:k==='die'?1.0:k==='roar'?0.7:0.6,()=>sfx[k]());
 for(let i=0;i<8;i++){out['mt'+i]=await render(2.3,()=>tone(SCALE[i],2.2,'triangle',.035));out['mtl'+i]=await render(2.3,()=>tone(SCALE[i]*.5,2.2,'triangle',.035));
  out['ms'+i]=await render(1.9,()=>tone(SCALE[i]*1.5,1.8,'sine',.02));out['msl'+i]=await render(1.9,()=>tone(SCALE[i]*.75,1.8,'sine',.02));}
 out.mlow=await render(3.6,()=>tone(SCALE[0]/2,3.5,'sine',.04));out.mlowl=await render(3.6,()=>tone(SCALE[0]/4,3.5,'sine',.04));
 return out;};
