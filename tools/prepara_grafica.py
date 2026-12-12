#!/usr/bin/env python3
"""Copia e ridimensiona la grafica originale del modulo TTS (dei, tabellone delle offerte, carte senza testo,
segnalini) in assets/img. Uso: python3 tools/prepara_grafica.py <cartella Mods>"""
import sys, os, glob
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MOD = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/mod/Mods'
O = R + '/assets/img'
os.makedirs(O + '/dei', exist_ok=True); os.makedirs(O + '/segnalini', exist_ok=True); os.makedirs(O + '/sagome', exist_ok=True)
def img(h): return Image.open(glob.glob(MOD + '/Images/*' + h + '*')[0])
def salva(im, p, lato=None, q=88):
    im = im.convert('RGBA') if im.mode in ('RGBA', 'LA', 'P') else im.convert('RGB')
    if lato and max(im.size) > lato:
        im.thumbnail((lato, lato))
    im.save(p, quality=q)
DEI = {'zeus': ('B0849B12F9', '10BFA7BF34'), 'poseidone': ('43DAC743D8', '359C1529F5'), 'era': ('32F877CB2E', 'BC0086BC77'),
       'ares': ('6A8D3B6309', '482D1D2F09'), 'atena': ('E73A8870A4', '20026E1487')}
for n, (f, b) in DEI.items():
    salva(img(f), f'{O}/dei/{n}.webp', 1100)
    salva(img(b), f'{O}/dei/{n}_retro.webp', 760)
board = img('D31ACEF5050A').convert('RGB')
salva(board, f'{O}/tabellone_offerte.webp', 2000)
# Apollo: riquadro giallo del tabellone delle offerte
w, h = board.size
salva(board.crop((int(w * .235), int(h * .7125), int(w * .76), int(h * .802))), f'{O}/dei/apollo.webp', 1100)
salva(img('C4AA9EF97FE5'), f'{O}/sacerdotessa.webp', 420)
salva(img('CEF179B3E549'), f'{O}/filosofo.webp', 420)
salva(img('78435DF3'), f'{O}/segnalini/prosperita.webp', 200)
for n, hh in {'tempio': 'F1A3465C', 'universita': '94CFDFD8', 'porto': '43AA4900', 'fortezza': '950081F8'}.items():
    salva(img(hh), f'{O}/segnalini/{n}.webp', 240)
sheet = img('7471395FB892').convert('RGBA')
BON = {0: 'due_truppe', 1: 'prosperita', 3: 'tre_oro', 4: 'due_flotte', 14: 'edificio', 18: 'sacerdotessa', 21: 'creatura', 23: 'truppa_flotta'}
for i, n in BON.items():
    salva(sheet.crop(((i % 8) * 128, (i // 8) * 128, (i % 8 + 1) * 128, (i // 8 + 1) * 128)), f'{O}/segnalini/bonus_{n}.webp')
# sagome di cartone (eroi e creature senza miniatura nel modulo)
SAG = {'achille': 'C717B4F0', 'ippolita': 'B66BB689', 'leto': 'D4ED0B4B', 'penelope': 'B8FA1D0E', 'antigone': '061FFFC0',
       'pericle': '68E5DB27', 'eracle': 'E95FCEF3', 'tifone': 'FA505651', 'chirone': 'E2B3CDA2', 'gerione': 'D1A45C54',
       'nereide': '07EF0D62', 'cariddi': '183F853D', 'cinghiale': '26447303'}
for n, hh in SAG.items():
    salva(img(hh), f'{O}/sagome/{n}.webp', 520)
# dado: facce 0 1 1 2 2 3 (texture del modulo)
salva(img('702B34C3F8C2'), f'{O}/dado.webp', 512)
print('grafica pronta')
