import sys; sys.path.insert(0,'/home/claude/tools')
from render_map import *
import cv2, json, numpy as np
SRC='/home/claude/src'
can=np.load(SRC+'/map/globale.npy'); minx,maxz,ppu=json.load(open(SRC+'/map/geo.json'))
raw={}
for f in ('aree_a.json','aree_b.json'): raw.update(json.load(open(SRC+'/map/'+f)))
ovr=json.load(open(SRC+'/override_aree.json'))
c=json.load(open(SRC+'/catalogo.json'))
tinfo={int(e['nome'].split()[-1]):e for e in c if e['nome'].startswith('Map Tile ')}
mesh=glob.glob(SRC+'/mod/Mods/Models/*D2A710CF.obj')[0]
V,T,F=load_obj(mesh)
# affine (u,v)->(x,z) locale per la faccia superiore
pairs={}
for f in F:
    for a,b in f:
        if V[a][1]>0.05: pairs[(a,b)]=1
A=[];B=[]
for a,b in pairs:
    u,v=T[b]; A.append([u,v,1]); B.append([V[a][0],V[a][2]])
A=np.array(A);B=np.array(B)
coef,res,_,_=np.linalg.lstsq(A,B,rcond=None)
print('residuo affine', np.abs(A@coef-B).max())
def tilepx_to_world(n,px,py):
    tw,th=1374,2074
    u=px/tw; v=1-py/th
    lx,lz=np.array([u,v,1])@coef
    e=tinfo[n]; x,y,z=xf((lx,0,lz),e['pos'],e['rot'][1],(1,1,1))
    return [round(float(x),3),round(float(z),3)]
def world_to_px(x,z): return (x-minx)*ppu,(maxz-z)*ppu
regions={}
for n_s,regs in raw.items():
    n=int(n_s)
    for r in regs:
        gid=n*100+r['id']
        o=ovr.get(n_s,{}).get(str(r['id']),{})
        regions[gid]={'id':gid,'tessera':n,'tipo':r['tipo'],'corn':o.get('corn',r['corn']),'sac':r['sac'],
            'siti':[tilepx_to_world(n,x,y) for x,y in r['siti']]}
# adiacenze
ids=[g for g in regions if (can==g).any()]
missing=[g for g in regions if g not in ids]
print('regioni non presenti nella composizione',missing)
k=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(13,13))
adj={g:set() for g in ids}
for g in ids:
    m=(can==g).astype(np.uint8)
    d=cv2.dilate(m,k)
    nb=np.unique(can[(d>0)&(m==0)])
    for h in nb:
        if h and h!=g and h in adj:
            # conta contatto minimo
            cnt=int(((can==h)&(d>0)).sum())
            if cnt>25: adj[g].add(int(h))
for g in ids:
    for h in list(adj[g]): adj[h].add(g)
# centroidi, ancore
H,W=can.shape
for g in ids:
    m=(can==g).astype(np.uint8)
    dt=cv2.distanceTransform(m,cv2.DIST_L2,5)
    ys,xs=np.nonzero(dt>max(6,dt.max()*0.35))
    pts=np.float32(np.c_[xs,ys])
    K=min(7,max(1,len(pts)//50))
    if len(pts)>=K:
        _,lab,cen=cv2.kmeans(pts,K,None,(cv2.TERM_CRITERIA_EPS+cv2.TERM_CRITERIA_MAX_ITER,30,0.5),3,cv2.KMEANS_PP_CENTERS)
    else: cen=pts
    y0,x0=np.unravel_index(dt.argmax(),dt.shape)
    def tw(x,y): return [round(float(x/ppu+minx),3),round(float(maxz-y/ppu),3)]
    R=regions[g]; R['centro']=tw(x0,y0); R['ancore']=[tw(x,y) for x,y in cen]; R['adiacenti']=sorted(adj[g])
    R['raggio']=round(float(dt.max()/ppu),3)
    # contorno semplificato
    cnts,_=cv2.findContours(m,cv2.RETR_EXTERNAL,cv2.CHAIN_APPROX_SIMPLE)
    cc=max(cnts,key=cv2.contourArea); cc=cv2.approxPolyDP(cc,2.5,True)
    R['contorno']=[tw(p[0][0],p[0][1]) for p in cc]
# isole
land=[g for g in ids if regions[g]['tipo']=='terra']
isl={};nx=0
for g in land:
    if g in isl: continue
    nx+=1; st=[g]
    while st:
        a=st.pop()
        if a in isl: continue
        isl[a]=nx
        st+= [b for b in adj[a] if regions[b]['tipo']=='terra' and b not in isl]
for g in land: regions[g]['isola']=isl[g]
out={'regioni':{str(g):regions[g] for g in ids},'geo':{'minx':minx,'maxz':maxz,'ppu':ppu,'w':W,'h':H}}
json.dump(out,open(SRC+'/map/grafo.json','w'),indent=0)
print(len(ids),'regioni', len(land),'terre', nx,'isole')
for g in sorted(ids): 
    R=regions[g]; print(g,R['tipo'][0],'c%d s%d %s'%(R['corn'],len(R['siti']),'P' if R['sac'] else ' '), 'isola',R.get('isola','-'),'adj',R['adiacenti'])
