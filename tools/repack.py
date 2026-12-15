"""Repack the 'tiles' and 'ents' atlases into as few 4096x4096 pages as possible ('main'), so the renderer switches textures less."""
import json, os
from PIL import Image
ART = os.path.join(os.path.dirname(__file__), '..', 'art')
meta = json.load(open(f'{ART}/atlas.json'))
fr = meta['frames']
cache = {}
items = []
for k, f in fr.items():
    if f[0] not in ('tiles', 'ents'):
        continue
    pg = f'{f[0]}_{int(f[1])}'
    if pg not in cache:
        cache[pg] = Image.open(f'{ART}/{pg}.png').convert('RGBA')
    im = cache[pg].crop((int(f[2]), int(f[3]), int(f[2]) + int(f[4]), int(f[3]) + int(f[5])))
    items.append((k, im, f[6:]))
items.sort(key=lambda t: -t[1].height)
S, pad = 4096, 2
pages = []; x = y = sh = 0; page = None
for k, im, rest in items:
    w, h = im.width + pad, im.height + pad
    if page is None or x + w > S:
        x = 0; y += sh; sh = 0
    if page is None or y + h > S:
        page = Image.new('RGBA', (S, S)); pages.append(page); x = y = sh = 0
    page.paste(im, (x, y))
    fr[k] = ['main', len(pages) - 1, x, y, im.width, im.height] + rest
    x += w; sh = max(sh, h)
for i, p in enumerate(pages):
    bb = p.getbbox(); hh = 256
    while hh < bb[3]: hh *= 2
    p.crop((0, 0, S, hh)).save(f'{ART}/main_{i}.png')
for pg in cache:
    for suf in ('', '_n'):
        fn = f'{ART}/{pg}{suf}.png'
        if os.path.exists(fn): os.remove(fn)
        if os.path.exists(fn + '.import'): os.remove(fn + '.import')
json.dump(meta, open(f'{ART}/atlas.json', 'w'), separators=(',', ':'))
print('pages', len(pages), [p.size for p in pages])
