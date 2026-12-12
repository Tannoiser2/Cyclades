#!/usr/bin/env python3
"""Ricompone in italiano le carte Creatura ed Eroe del modulo TTS, con la grafica originale.

Cancella i testi inglesi (inpainting) e ci scrive sopra i testi italiani di assets/dati/carte.json.
Uso: python3 tools/carte.py <cartella del modulo TTS estratto (Mods)>
"""
import sys, os, glob, json
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
Image.MAX_IMAGE_PIXELS = None
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MOD = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/mod/Mods'
OUT = R + '/assets/img/carte'
os.makedirs(OUT, exist_ok=True)
F = R + '/assets/font/'
D = json.load(open(R + '/assets/dati/carte.json', encoding='utf-8'))
CW, CH = 609, 941

def img(h):
    return Image.open(glob.glob(MOD + '/Images/*' + h + '*')[0]).convert('RGB')

CRE = img('98A7E4138928')
ERO = img('AFCF7E0204A4')

def carta(sheet, i, cols):
    return np.array(sheet.crop(((i % cols) * CW, (i // cols) * CH, (i % cols + 1) * CW, (i // cols + 1) * CH)))

def trova(a, tp, x0, x1, y0, y1):
    r = cv2.matchTemplate(a[y0:y1, x0:x1], tp, cv2.TM_CCOEFF_NORMED)
    _, mv, _, ml = cv2.minMaxLoc(r)
    return ml[0] + x0, ml[1] + y0, mv

def font(nome, s):
    return ImageFont.truetype(F + nome, s)

def a_capo(d, testo, f, larg):
    righe = []
    for par in testo.split('\n'):
        r = ''
        for w in par.split():
            p = (r + ' ' + w).strip()
            if d.textlength(p, font=f) <= larg:
                r = p
            else:
                if r:
                    righe.append(r)
                r = w
        righe.append(r)
    return righe

def scrivi(im, box, testo, nome_font, colore, smax, smin=14, interl=1.12, ombra=None, centrato=True):
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = box
    for s in range(smax, smin - 1, -1):
        f = font(nome_font, s)
        righe = a_capo(d, testo, f, x1 - x0)
        h = int(s * interl) * len(righe)
        if h <= y1 - y0 and all(d.textlength(r, font=f) <= x1 - x0 for r in righe):
            break
    y = y0 + (y1 - y0 - h) // 2
    for r in righe:
        w = d.textlength(r, font=f)
        x = x0 + ((x1 - x0) - w) / 2 if centrato else x0
        if ombra:
            d.text((x + 1, y + 2), r, font=f, fill=ombra)
        d.text((x, y), r, font=f, fill=colore)
        y += int(s * interl)
    return s

def cancella(a, box, maschera_fn, dil=4):
    x0, y0, x1, y1 = box
    sub = a[y0:y1, x0:x1]
    m = maschera_fn(sub).astype(np.uint8) * 255
    m = cv2.dilate(m, np.ones((dil, dil), np.uint8), iterations=2)
    sub2 = cv2.inpaint(np.ascontiguousarray(sub), m, 7, cv2.INPAINT_TELEA)
    a[y0:y1, x0:x1] = sub2

def estensione(a, cy, cond):
    # colonne del cartiglio: quelle in cui il fondo del cartiglio copre almeno metà della fascia
    fascia = a[cy - 17:cy + 17].astype(int)
    fr = cond(fascia).mean(0)
    ok = fr > 0.42
    x0 = x1 = CW // 2
    while x0 > 16 and ok[x0 - 16:x0].any():
        x0 -= 1
    while x1 < CW - 16 and ok[x1:x1 + 16].any():
        x1 += 1
    return (x0, x1) if x1 - x0 > 120 else (150, 459)

def larghezza(a, cy, cond):
    # estensione orizzontale del cartiglio attorno al centro della carta
    riga = a[cy - 6:cy + 6].astype(int)
    ok = np.median(cond(riga).astype(np.uint8), axis=0) > 0
    x0 = x1 = CW // 2
    buchi = 0
    while x0 > 10 and (ok[x0 - 1] or buchi < 25):
        buchi = 0 if ok[x0 - 1] else buchi + 1
        x0 -= 1
    buchi = 0
    while x1 < CW - 10 and (ok[x1] or buchi < 25):
        buchi = 0 if ok[x1] else buchi + 1
        x1 += 1
    return max(40, x0 + 20), min(CW - 40, x1 - 20)

def lum(s):
    return s.astype(int).mean(2)

# --- modelli per trovare i cartigli
k = carta(CRE, 0, 10)
T_CRE = k[548:650, 4:132].copy()
o = carta(ERO, 0, 5)
T_ERO = o[492:590, 4:120].copy()
T_ELMO = o[780:850, 30:110].copy()

CY_FISSI = {'ippalettrione': 653}   # qui il motivo dorato viene trovato male

def creature():
    for c in D['creature']:
        a = carta(CRE, c['i'], 10)
        x, y, s = trova(a, T_CRE, 0, 180, 380, 760)
        cy = CY_FISSI.get(c['id'], y + 59)   # centro del cartiglio del nome
        # nome: lettere chiare nel riquadro scuro
        bx0, bx1 = estensione(a, cy, lambda r: lum(r) < 72)
        nb = (bx0 + 4, cy - 26, bx1 - 4, cy + 24)
        cancella(a, nb, lambda s: lum(s) > 110, 3)
        # testo: dal fondo del cartiglio al bordo greco
        tb = (14, cy + 30, 595, 902)
        cancella(a, tb, lambda s: lum(s) > 120, 3)
        im = Image.fromarray(a)
        scrivi(im, (bx0 + 16, cy - 23, bx1 - 16, cy + 21), c['n'].upper(), 'Cinzel-Bold.ttf', (236, 214, 158), 42, 18)
        y0 = cy + 34
        if c.get('posa'):
            # icona del segnaposto lasciata dov'era? la ridisegno: piccolo segno
            h = scrivi(im, (40, y0, 590, y0 + 54), c['posa'], 'Alegreya-Regular.ttf', (190, 220, 235), 31, 18)
            y0 += 58
        scrivi(im, (34, y0, 575, 896), c['t'], 'Alegreya-Regular.ttf', (236, 230, 220), 46, 18, ombra=(20, 16, 12))
        im.save(f"{OUT}/cr_{c['id']}.webp", quality=88)
    # dorso
    Image.fromarray(carta(CRE, 31, 10)).save(f'{OUT}/cr_dorso.webp', quality=86)

def eroi():
    for e in D['eroi']:
        a = carta(ERO, e['i'], 5)
        x, y, s = trova(a, T_ERO, 0, 180, 400, 760)
        cy = y + 52
        ex, ey, se = trova(a, T_ELMO, 0, 160, 700, 930)
        bar = ey - 14   # inizio della fascia del sacrificio
        bx0, bx1 = estensione(a, cy, lambda r: (lum(r) > 150) & (r.max(2) - r.min(2) < 45))
        nb = (bx0 + 4, cy - 26, bx1 - 4, cy + 24)
        cancella(a, nb, lambda s: lum(s) < 120, 3)
        mb = (14, cy + 30, 595, bar - 2)
        cancella(a, mb, lambda s: lum(s) < 130, 3)
        rb = (112, bar - 40, 598, 900)
        cancella(a, rb, lambda s: (s[:, :, 0].astype(int) - s[:, :, 2].astype(int) > 50) & (lum(s) < 190), 3)
        im = Image.fromarray(a)
        scrivi(im, (bx0 + 16, cy - 23, bx1 - 16, cy + 21), e['n'].upper(), 'Cinzel-Bold.ttf', (58, 52, 50), 42, 18)
        scrivi(im, (30, cy + 32, 580, bar - 6), e['m'], 'Alegreya-Regular.ttf', (38, 30, 26), 42, 18)
        scrivi(im, (124, bar + 8, 590, 896), e['s'], 'Alegreya-Bold.ttf', (160, 40, 30), 34, 16, centrato=False)
        im.save(f"{OUT}/er_{e['id']}.webp", quality=88)
    Image.fromarray(carta(ERO, 19, 5)).save(f'{OUT}/er_dorso.webp', quality=86)

if __name__ == '__main__':
    creature()
    eroi()
    print('carte pronte in', OUT)
