# Rasterizza le tessere arcipelago del modulo TTS viste dall'alto
import json,math,os,sys,glob
import numpy as np
from PIL import Image, ImageDraw
SRC='/home/claude/src'
def load_obj(p):
    V=[];T=[];F=[]
    for l in open(p):
        s=l.split()
        if not s: continue
        if s[0]=='v': V.append([float(x) for x in s[1:4]])
        elif s[0]=='vt': T.append([float(x) for x in s[1:3]])
        elif s[0]=='f':
            idx=[(int(a.split('/')[0])-1,int(a.split('/')[1])-1) for a in s[1:]]
            for i in range(1,len(idx)-1): F.append((idx[0],idx[i],idx[i+1]))
    return np.array(V),np.array(T),F
def xf(v,pos,roty,scale,flipx=True):
    x,y,z=v
    if flipx: x=-x
    x*=scale[0];y*=scale[1];z*=scale[2]
    t=math.radians(roty)
    xr=x*math.cos(t)+z*math.sin(t); zr=-x*math.sin(t)+z*math.cos(t)
    return xr+pos[0], y, zr+pos[2]
def render(tiles, ppu=40, side='top', out=None, flipx=True):
    # tiles: list of (texpath,pos,roty)
    mesh=glob.glob(SRC+'/mod/Mods/Models/*D2A710CF.obj')[0]
    V,T,F=load_obj(mesh)
    pts=[]
    for tex,pos,ry in tiles:
        for v in V: pts.append(xf(v,pos,ry,(1,1,1),flipx))
    pts=np.array(pts); minx,maxx=pts[:,0].min()-1,pts[:,0].max()+1; minz,maxz=pts[:,2].min()-1,pts[:,2].max()+1
    W=int((maxx-minx)*ppu); H=int((maxz-minz)*ppu)
    canvas=Image.new('RGBA',(W,H),(0,0,0,0))
    def scr(p): return ((p[0]-minx)*ppu, (maxz-p[2])*ppu)
    for k,(tex,pos,ry) in enumerate(tiles):
        im=Image.open(tex).convert('RGBA'); tw,th=im.size
        for f in F:
            ys=[V[a][1] for a,_ in f]
            if side=='top' and min(ys)<0.05: continue
            if side=='bot' and max(ys)>-0.05: continue
            S=[scr(xf(V[a],pos,ry,(1,1,1),flipx)) for a,_ in f]
            U=[(T[b][0]*tw,(1-T[b][1])*th) for _,b in f]
            # affine screen->tex
            A=np.array([[S[i][0],S[i][1],1] for i in range(3)]); 
            if abs(np.linalg.det(A))<1e-6: continue
            cx=np.linalg.solve(A,[U[i][0] for i in range(3)]); cy=np.linalg.solve(A,[U[i][1] for i in range(3)])
            xs=[s[0] for s in S]; ys2=[s[1] for s in S]
            x0,y0=int(min(xs)),int(min(ys2)); x1,y1=int(max(xs))+2,int(max(ys2))+2
            w,h=x1-x0,y1-y0
            if w<=0 or h<=0: continue
            data=(cx[0],cx[1],cx[0]*x0+cx[1]*y0+cx[2], cy[0],cy[1],cy[0]*x0+cy[1]*y0+cy[2])
            patch=im.transform((w,h),Image.AFFINE,data,resample=Image.BILINEAR)
            m=Image.new('L',(w,h),0); ImageDraw.Draw(m).polygon([(s[0]-x0,s[1]-y0) for s in S],fill=255)
            canvas.paste(patch,(x0,y0),m)
    if out: canvas.save(out)
    return canvas,(minx,maxz,ppu)
if __name__=='__main__':
    c=json.load(open(SRC+'/catalogo.json'))
    tiles=[(e['tex'],e['pos'],e['rot'][1]) for e in c if e['nome'].startswith('Map Tile ') and e['path']=='']
    flip = sys.argv[1]=='1' if len(sys.argv)>1 else True
    render(tiles,ppu=20,out=SRC+'/prev/map_test.png',flipx=flip)
