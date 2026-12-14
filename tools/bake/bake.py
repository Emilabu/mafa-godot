import asyncio, json, base64, io, sys, os
from PIL import Image
from playwright.async_api import async_playwright
OUT='/home/claude/mafa-godot/art'
os.makedirs(OUT,exist_ok=True)
def img(durl): return Image.open(io.BytesIO(base64.b64decode(durl.split(',',1)[1]))).convert('RGBA')

class Packer:
    def __init__(s,name,size=2048,pad=2):
        s.name,s.size,s.pad=name,size,pad;s.items=[]
    def add(s,key,im,meta): s.items.append((key,im,meta))
    def pack(s,frames):
        items=sorted(s.items,key=lambda t:-t[1].height)
        pages=[];x=y=sh=0;page=None
        for key,im,meta in items:
            w,h=im.width+s.pad,im.height+s.pad
            if page is None or x+w>s.size:
                x=0;y+=sh;sh=0
            if page is None or y+h>s.size:
                page=Image.new('RGBA',(s.size,s.size),(0,0,0,0));pages.append(page);x=y=sh=0
            page.paste(im,(x,y));frames[key]=[s.name,len(pages)-1,x,y,im.width,im.height]+meta
            x+=w;sh=max(sh,h)
        for i,p in enumerate(pages):
            bb=p.getbbox() or (0,0,1,1);hh=1
            while hh<bb[3]:hh*=2
            p.crop((0,0,s.size,hh)).save(f'{OUT}/{s.name}_{i}.png')
        return len(pages)

async def main():
    frames={}
    async with async_playwright() as p:
        b=await p.chromium.launch();pg=await b.new_page()
        errs=[];pg.on('pageerror',lambda e:errs.append(str(e)))
        await pg.goto('file:///home/claude/bake/bake.html');await pg.wait_for_timeout(1500)
        if errs: print(errs)
        B=lambda js: pg.evaluate(js)
        # tiles
        tp=Packer('tiles',2048)
        sp=await B('__bake.sprites()')
        fire=sp.pop('fire')
        smeta={}
        for k,v in sp.items():
            im=img(v['png']);tp.add('T:'+k,im,[0,0,2]);smeta[k]=[v['w'],v['h'],v['ax'],v['ay']]
        for i,d in enumerate(fire): tp.add('FIRE:%d'%i,img(d),[0,0,2])
        print('tiles pages',tp.pack(frames))
        # entities
        ep=Packer('ents',2048)
        mk=await B('__bake.monKeys()')
        looks={}
        for i in range(0,len(mk),10):
            r=await B('__bake.mons(%s)'%json.dumps(mk[i:i+10]))
            for k,v in r.items():
                looks['M:'+k]={'s':v['s']}
                for n,f in v['fr'].items():
                    if f.get('e'): continue
                    ep.add('M:%s:%s'%(k,n),img(f['png']),[f['ox'],f['oy'],v['BS']])
            print('mons',i,flush=True)
        r=await B('__bake.pets()')
        for k,v in r.items():
            looks['T:'+k]={'s':v['s']}
            for n,f in v['fr'].items():
                if not f.get('e'): ep.add('T:%s:%s'%(k,n),img(f['png']),[f['ox'],f['oy'],v['BS']])
        r=await B('__bake.npcs()')
        for k,v in r.items():
            f=v['fr']['s'];ep.add('N:%s:s'%k,img(f['png']),[f['ox'],f['oy'],v['BS']])
        for wt,orb in [('sword',None),('blade',None),('mace',None),('staff','#8ad0ff'),('staffg','#ffe46a'),('fan',None),('axe',None),('trident',None),('club',None),('pick',None)]:
            r=await B('__bake.weapon(%s,%s)'%(json.dumps('staff' if wt=='staffg' else wt),json.dumps(orb)))
            for n,f in r.items():
                if not f.get('e'): ep.add('W:%s:%s'%(wt,n),img(f['png']),[f['ox'],f['oy'],2.1])
        print('ents pages',ep.pack(frames),flush=True)
        # player bodies: black & white renders with identical layout
        pb=Packer('pb',2048);pw=[]
        for cls in ['warrior','wizard','taoist']:
            for helm in [0,1]:
                rb=await B('__bake.player(%s,%d,"#000000")'%(json.dumps(cls),helm))
                rw=await B('__bake.player(%s,%d,"#ffffff")'%(json.dumps(cls),helm))
                for n in rb:
                    fb,fw=rb[n],rw[n]
                    ib,iw=img(fb['png']),img(fw['png'])
                    # union canvas
                    x0=min(fb['ox'],fw['ox']);y0=min(fb['oy'],fw['oy'])
                    x1=max(fb['ox']+fb['w'],fw['ox']+fw['w']);y1=max(fb['oy']+fb['h'],fw['oy']+fw['h'])
                    cb=Image.new('RGBA',(int(x1-x0),int(y1-y0)));cb.paste(ib,(int(fb['ox']-x0),int(fb['oy']-y0)))
                    cw=Image.new('RGBA',(int(x1-x0),int(y1-y0)));cw.paste(iw,(int(fw['ox']-x0),int(fw['oy']-y0)))
                    key='P:%s:%d:%s'%(cls,helm,n)
                    pb.add(key,cb,[x0,y0,2.1]);pw.append((key,cw))
        n=pb.pack(frames)
        pages=[Image.new('RGBA',(2048,2048)) for _ in range(n)]
        for key,cw in pw:
            f=frames[key];pages[f[1]].paste(cw,(f[2],f[3]))
        for i,pimg in enumerate(pages):
            h=Image.open(f'{OUT}/pb_{i}.png').height
            pimg.crop((0,0,2048,h)).save(f'{OUT}/pw_{i}.png')
        print('pb pages',n)
        # icons
        il=await B('__bake.iconList()')
        ic=await B('__bake.icons(%s)'%json.dumps(il))
        ip=Packer('icons',1024)
        for k,v in ic.items(): ip.add('I:'+k,img(v),[0,0,1])
        print('icon pages',ip.pack(frames))
        por=await B('__bake.portraits()')
        for k,v in por.items(): img(v).save(f'{OUT}/portrait_{k}.png')
        meta={'frames':frames,'spr':smeta,'looks':looks}
        json.dump(meta,open(f'{OUT}/atlas.json','w'),separators=(',',':'))
        await b.close()
asyncio.run(main())
