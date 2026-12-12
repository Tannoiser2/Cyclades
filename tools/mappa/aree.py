import sys; sys.path.insert(0,'/home/claude/tools')
from icone import *
import random, os
OVR=json.load(open(SRC+'/override_aree.json')) if os.path.exists(SRC+'/override_aree.json') else {}
def analyze(n, kland=9):
    img=T(n)
    _,out,sea,land,white=segment(img,scale=1.0)
    k3=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(3,3))
    kl=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(kland,kland))
    seaO=cv2.morphologyEx(sea.astype(np.uint8),cv2.MORPH_OPEN,k3)
    # terra: riempi i buchi (icone) poi apri per separare ponti sottili
    landF=land.astype(np.uint8)
    landO=cv2.morphologyEx(landF,cv2.MORPH_OPEN,kl)
    regs=[]
    lab=np.zeros(img.shape[:2],np.int32)
    nid=1
    for typ,m,mina in (('mare',seaO,20000),('terra',landO,20000)):
        comps,l=components(m,mina)
        for i,a,ce in comps:
            lab[l==i]=nid; regs.append({'id':nid,'tipo':typ,'area':int(a),'c':[float(ce[0]),float(ce[1])]}); nid+=1
    # espandi le etichette per coprire linee bianche/icone (entro la tessera)
    inside=(~out).astype(np.uint8)
    mk=lab.copy().astype(np.int32)
    # watershed su immagine
    mk[(out)]=-1
    m2=mk.copy(); m2[m2<0]=0
    # marcatore per l'esterno
    OUT=nid; m2[out & (cv2.erode(out.astype(np.uint8),k3,iterations=3)>0)]=OUT
    ws=cv2.watershed(cv2.GaussianBlur(img,(3,3),0),m2.astype(np.int32))
    ws[ws==OUT]=0; ws[ws<0]=0
    icons=[d for d in detect(img) if d[3]>0.8]
    for r in regs: r['siti']=[];r['corn']=0;r['sac']=0
    for k,x,y,s in icons:
        rid=int(ws[y,x])
        if rid==0: 
            # cerca vicino
            win=ws[max(0,y-40):y+40,max(0,x-40):x+40]; v=win[win>0]
            rid=int(np.bincount(v).argmax()) if len(v) else 0
        r=[r for r in regs if r['id']==rid]
        if not r: continue
        r=r[0]
        if k=='sito': r['siti'].append([x,y])
        elif k=='corn1': r['corn']+=1
        elif k=='corn2': r['corn']+=2
        elif k=='sacerdotessa': r['sac']+=1
        r.setdefault('icone',[]).append([k,x,y])
    return img,ws,regs
def vis(n,img,ws,regs):
    v=img.copy()//2
    random.seed(1)
    for r in regs:
        col=np.array([random.randint(80,255),random.randint(80,255),random.randint(80,255)])
        v[ws==r['id']]=(v[ws==r['id']]+col)//2
    for r in regs:
        x,y=map(int,r['c'])
        cv2.putText(v,'%d%s c%d s%d %s'%(r['id'],'M' if r['tipo']=='mare' else 'T',r['corn'],len(r['siti']),'P' if r['sac'] else ''),(x-60,y),0,1.1,(255,255,255),3)
        for ic in r.get('icone',[]): cv2.circle(v,(ic[1],ic[2]),18,(255,255,255),3)
    return Image.fromarray(v).resize((687,518))
if __name__=='__main__':
    tiles=sys.argv[1:] or [str(i) for i in range(1,13)]
    res={}
    ims=[]
    for n in tiles:
        img,ws,regs=analyze(n); res[n]=regs; ims.append(vis(n,img,ws,regs))
        np.save(SRC+'/map/ws_%s.npy'%n,ws.astype(np.int16))
    json.dump(res,open(SRC+'/map/aree_raw.json','w'))
    cols=3; W,H=687,518
    sheet=Image.new('RGB',(W*cols,H*((len(ims)+cols-1)//cols)))
    for i,im in enumerate(ims): sheet.paste(im,((i%cols)*W,(i//cols)*H))
    sheet.save(SRC+'/prev/aree.jpg',quality=85)
