#!/usr/bin/env python3
"""Converte i modelli 3D del modulo TTS (OBJ + texture) in GLB per Godot, centrati, con la base a terra
e scalati all'altezza giusta per il tabellone. Uso: python3 tools/modelli.py <cartella Mods>"""
import sys, os, glob, io
import numpy as np, trimesh
from PIL import Image
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
MOD = sys.argv[1] if len(sys.argv) > 1 else '/home/claude/src/mod/Mods'
OUT = R + '/assets/modelli'
os.makedirs(OUT, exist_ok=True)
# nome: (mesh, texture, altezza in unità del tabellone)
M = {
 'truppa_blu': ('69587C6D', '7919A6FC', 1.0), 'truppa_giallo': ('8791B193', 'BBBEE7E7', 1.0),
 'truppa_rosso': ('E8F9EDA2', 'AD854B8F', 1.0), 'truppa_verde': ('3ECA2B8F', '147E614D', 1.0),
 'truppa_viola': ('1F3E65B9', '867F667C', 1.0),
 'flotta_blu': ('5CF09C8C', 'B248D384', 0.75), 'flotta_giallo': ('6F8F5E7D', '53D1B5BF', 0.75),
 'flotta_rosso': ('CF4851BF', 'F1AEC96F', 0.75), 'flotta_verde': ('42C812E3', '0F5C790B', 0.75),
 'flotta_viola': ('CBD6A046', '3CF8B5DD', 0.75),
 'controllo_blu': ('97D3C766', '8C2DCC13', 1.0), 'controllo_giallo': ('F1E74D0A', 'ED77B3DB', 1.0),
 'controllo_rosso': ('7662214A', '371767C1', 1.0), 'controllo_verde': ('14A205B4', 'CB015575', 1.0),
 'controllo_viola': ('9F609C81', '9E3E6F5D', 1.0),
 'offerta_blu': ('45F5EE82', '4AA3D427', 1.0), 'offerta_giallo': ('45EA20F1', '8EEB25E4', 1.0),
 'offerta_verde': ('09FE4590', '440B8AC1', 1.0), 'offerta_rosso': ('61992956', '55BDB47A', 1.0),
 'offerta_viola': ('5A2F01C0', 'E3252933', 1.0),
 'mercenario': ('A7CFCC4AA5', '1FCFD357', 1.0),
 'metropoli': ('13E22B54', '9C49E872', 1.5),
 'prosperita': ('6FE34E7A', '78435DF3', 0.7),
 'aiace': ('BDF02623AB', 'FB5F23D7', 1.45), 'creso': ('6B200409D5', 'EE4D5D7E', 1.45),
 'ettore': ('2590388EB3', '9AEEF303', 1.45), 'elena': ('0F4DFDFC09', 'FDA1CC4D', 1.45),
 'perseo': ('1CAC10ED3B', '32D04099', 1.45), 'giasone': ('5FE72E89A8', 'EE9F74EB', 1.45),
 'pandora': ('1326666DD8', '983302C7', 1.45), 'pentesilea': ('12FA2F9B52', '972806BC', 1.45),
 'odisseo': ('F8521B6A47', 'FF9F5625', 1.45),
 'idra': ('115F0ACE57', 'FD9AA7F2', 2.0), 'cerbero': ('BDF531181E', '426C1CDC', 1.9),
 'polifemo': ('C2A171F59C', 'EA7DA61B', 2.3), 'minotauro': ('013E447BCF', 'F7881F2E', 2.1),
 'kraken': ('8AD4F1CF14', '7E1B28F1', 1.9), 'medusa': ('F09939E154', '08E42428', 2.0),
}
def trova(h, cart):
    return glob.glob(f'{MOD}/{cart}/*{h}*')[0]
TINTA = {'blu': (0.01, 0.67, 1.0), 'giallo': (1.0, 0.8, 0.0), 'rosso': (1.0, 0.17, 0.12), 'verde': (0.0, 1.0, 0.41), 'viola': (0.89, 0.49, 0.91)}
for nome, (mh, th, alt) in M.items():
    m = trimesh.load(trova(mh, 'Models'), force='mesh', process=False)
    v = m.vertices.copy()
    v[:, 0] *= -1                                     # Unity/TTS ha l'asse X ribaltato
    m.faces = m.faces[:, ::-1].copy()
    lo, hi = v.min(0), v.max(0)
    v[:, 0] -= (lo[0] + hi[0]) / 2
    v[:, 2] -= (lo[2] + hi[2]) / 2
    v[:, 1] -= lo[1]
    if nome.startswith('controllo') or nome.startswith('prosperita') or nome == 'metropoli':
        v *= alt / max(1e-6, max(hi[0] - lo[0], hi[2] - lo[2]))   # gettoni piatti: conta il diametro
    else:
        v *= alt / max(1e-6, (hi[1] - lo[1]))
    m.vertices = v
    tex = Image.open(trova(th, 'Images')).convert('RGB')
    # nel modulo TTS il colore del giocatore è una tinta (ColorDiffuse) che moltiplica la texture
    col = nome.split('_')[-1]
    if col in TINTA:
        import numpy as np2
        a = np2.asarray(tex).astype(float)
        a = a * np2.array(TINTA[col]) * 1.7
        tex = Image.fromarray(np2.clip(a, 0, 255).astype('uint8'))
    lato = 1024 if alt >= 1.4 else 512
    if max(tex.size) > lato:
        tex.thumbnail((lato, lato))
    uv = m.visual.uv if hasattr(m.visual, 'uv') and m.visual.uv is not None else None
    mat = trimesh.visual.material.PBRMaterial(baseColorTexture=tex, metallicFactor=0.0, roughnessFactor=0.85)
    m.visual = trimesh.visual.TextureVisuals(uv=uv, material=mat)
    m.export(f'{OUT}/{nome}.glb')
    print(nome, len(m.faces), 'facce', os.path.getsize(f'{OUT}/{nome}.glb') // 1024, 'KB')
