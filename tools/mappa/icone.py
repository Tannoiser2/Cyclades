import sys; sys.path.insert(0,'/home/claude/tools')
from segmenta import *
c=json.load(open(SRC+'/catalogo.json'))
def T(n): return tile_img([e for e in c if e['nome']=='Map Tile '+n][0]['tex'])
def make_templates():
    t9=T('9'); t4=T('4')
    sp={'corn1':(t9,150,367,50,50),'corn2':(t9,825,722,56,74),'sito':(t9,383,345,44,40),'sacerdotessa':(t4,490,443,50,60)}
    return {k:im[y-h//2:y+h//2, x-w//2:x+w//2].copy() for k,(im,x,y,w,h) in sp.items()}
TEMPL=make_templates()
def detect(img,thr={'corn1':0.62,'corn2':0.62,'sito':0.6,'sacerdotessa':0.55}):
    g=img
    found=[]
    for k,tp in TEMPL.items():
        r=cv2.matchTemplate(g,tp,cv2.TM_CCOEFF_NORMED)
        th,tw=tp.shape[:2]
        while True:
            _,mv,_,ml=cv2.minMaxLoc(r)
            if mv<thr[k]: break
            x,y=ml; found.append((k,x+tw//2,y+th//2,float(mv)))
            r[max(0,y-th):y+th, max(0,x-tw):x+tw]=-1
    # risolvi sovrapposizioni corn1/corn2
    out=[]
    for f in sorted(found,key=lambda f:-f[3]):
        if any(abs(f[1]-o[1])<45 and abs(f[2]-o[2])<55 for o in out): continue
        out.append(f)
    return out
if __name__=='__main__':
    for n in sys.argv[1:]:
        img=T(n); d=detect(img); vis=img.copy()
        col={'corn1':(255,0,0),'corn2':(255,0,255),'sito':(0,255,0),'sacerdotessa':(255,255,0)}
        for k,x,y,s in d:
            cv2.circle(vis,(x,y),30,col[k],5); cv2.putText(vis,'%.2f'%s,(x-30,y-35),0,1,col[k],2)
        Image.fromarray(vis).resize((687,518)).save(SRC+'/prev/ic%s.png'%n)
        print(n,[(k,x,y,round(s,2)) for k,x,y,s in d])
