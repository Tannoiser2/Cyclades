#!/usr/bin/env python3
"""Prepara la mappa dell'arcipelago per Godot: immagine composta delle tessere, raster delle aree
(per cliccare e colorare le aree) e grafo delle aree (assets/dati/mappa.json).
Richiede i risultati di tools/mappa/*.py (segmentazione delle tessere del modulo TTS)."""
import sys, os, json, glob
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mappa'))
import numpy as np, cv2
from PIL import Image
from render_map import render
from componi import render_labels
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
SRC = '/home/claude/src'
c = json.load(open(SRC + '/catalogo.json'))
g = json.load(open(SRC + '/map/grafo.json'))
geo = g['geo']; minx, maxz, ppu = geo['minx'], geo['maxz'], geo['ppu']
tiles = [(e['tex'], e['pos'], e['rot'][1]) for e in c if e['nome'].startswith('Map Tile ') and e['path'] == '']
nums = [int(e['nome'].split()[-1]) for e in c if e['nome'].startswith('Map Tile ') and e['path'] == '']
# 1) immagine della mappa ad alta risoluzione (stessi confini del raster)
PPU_IMG = 64
im, (mx2, mz2, _) = render(tiles, ppu=PPU_IMG)
assert abs(mx2 - minx) < 1e-6 and abs(mz2 - maxz) < 1e-6
os.makedirs(R + '/assets/img', exist_ok=True)
im.save(R + '/assets/img/mappa.webp', quality=90, method=4)
im2 = im.copy(); im2.thumbnail((900, 900)); im2.save(R + '/assets/img/mappa_piccola.webp', quality=85)
# 2) raster delle aree: R = indice dell'area (1..), G = numero della tessera
can = np.load(SRC + '/map/globale.npy')
labs = []
for e, n in zip([e for e in c if e['nome'].startswith('Map Tile ') and e['path'] == ''], nums):
    full = np.zeros((2074, 1374), np.int32)
    # tutta la faccia superiore della tessera = n (le texture sono opache: uso la maschera non-bianca-esterna)
    from segmenta import segment, tile_img
    _, out, _, _, _ = segment(tile_img(e['tex']), scale=1.0)
    full[:1037][~out] = n
    labs.append((full, e['pos'], e['rot'][1]))
tl, _ = render_labels(labs, ppu=ppu)
reg = g['regioni']
ids = sorted(int(k) for k in reg)
idx = {gid: i + 1 for i, gid in enumerate(ids)}
rgb = np.zeros(can.shape + (3,), np.uint8)
for gid, i in idx.items():
    rgb[can == gid, 0] = i
rgb[:, :, 1] = tl.astype(np.uint8)
Image.fromarray(rgb).save(R + '/assets/img/aree.png')
# 3) grafo per Godot (coordinate di Godot: X = x, Z = -z del TTS)
def gd(p):
    return [round(p[0], 3), round(-p[1], 3)]
H, W = can.shape
def mare_vicino(p):
    x = int((p[0] - minx) * ppu); y = int((maxz - p[1]) * ppu)
    best = None
    for r in range(4, 120, 4):
        y0, y1, x0, x1 = max(0, y - r), min(H, y + r), max(0, x - r), min(W, x + r)
        sub = can[y0:y1, x0:x1]
        for gid in np.unique(sub):
            if gid and reg[str(gid)]['tipo'] == 'mare':
                return idx[int(gid)]
    return 0
aree = []
for gid in ids:
    r = reg[str(gid)]
    a = {'i': idx[gid], 'gid': gid, 'tessera': r['tessera'], 'tipo': 'T' if r['tipo'] == 'terra' else 'M',
         'corn': r['corn'], 'sac': r['sac'], 'centro': gd(r['centro']), 'raggio': r['raggio'],
         'ancore': [gd(p) for p in r['ancore']], 'adj': [idx[h] for h in r['adiacenti']]}
    if a['tipo'] == 'T':
        a['isola'] = r['isola']
        a['siti'] = [{'p': gd(s), 'mare': mare_vicino(s)} for s in r['siti']]
    aree.append(a)
out = {'geo': {'minx': minx, 'minz_g': -maxz, 'ppu': ppu, 'w': W, 'h': H, 'ppu_img': PPU_IMG},
       'aree': aree,
       'disposizioni': {'3': [10, 9, 1, 3, 7, 4], '4': [5, 9, 1, 8, 10, 7, 3, 4], '5': [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]}}
json.dump(out, open(R + '/assets/dati/mappa.json', 'w'), separators=(',', ':'))
print('aree', len(aree), 'immagine', im.size, 'raster', rgb.shape)
