# Compone la mappa globale delle aree (etichette) e calcola adiacenze e isole
import sys; sys.path.insert(0,'/home/claude/tools')
from render_map import *
import cv2
SRC='/home/claude/src'
def render_labels(tiles, ppu=40):
    mesh=glob.glob(SRC+'/mod/Mods/Models/*D2A710CF.obj')[0]
    V,T,F=load_obj(mesh)
    pts=np.array([xf(v,pos,ry,(1,1,1)) for _,pos,ry in tiles for v in V])
    minx,maxx=pts[:,0].min()-1,pts[:,0].max()+1; minz,maxz=pts[:,2].min()-1,pts[:,2].max()+1
    W=int((maxx-minx)*ppu); H=int((maxz-minz)*ppu)
    canvas=np.zeros((H,W),np.int32)
    def scr(p): return ((p[0]-minx)*ppu, (maxz-p[2])*ppu)
    for lab,pos,ry in tiles:
        th,tw=lab.shape
        for f in F:
            ys=[V[a][1] for a,_ in f]
            if min(ys)<0.05: continue
            S=np.float32([scr(xf(V[a],pos,ry,(1,1,1))) for a,_ in f])
            U=np.float32([(T[b][0]*tw,(1-T[b][1])*th) for _,b in f])
            M=cv2.getAffineTransform(S,U)
            x0,y0=int(S[:,0].min()),int(S[:,1].min()); x1,y1=int(S[:,0].max())+2,int(S[:,1].max())+2
            w,h=x1-x0,y1-y0
            if w<=0 or h<=0: continue
            M2=M.copy(); M2[:,2]+=M[:,0]*x0+M[:,1]*y0
            patch=cv2.warpAffine(lab.astype(np.float32),M2,(w,h),flags=cv2.INTER_NEAREST|cv2.WARP_INVERSE_MAP*0,borderValue=0) if False else None
            # campionamento manuale nearest
            yy,xx=np.mgrid[y0:y1,x0:x1]
            uu=(M[0,0]*xx+M[0,1]*yy+M[0,2]).astype(int); vv=(M[1,0]*xx+M[1,1]*yy+M[1,2]).astype(int)
            m=np.zeros((h,w),np.uint8); cv2.fillPoly(m,[np.int32(S-[x0,y0])],1)
            ok=(m>0)&(uu>=0)&(uu<tw)&(vv>=0)&(vv<th)&(yy<H)&(xx<W)&(yy>=0)&(xx>=0)
            vals=lab[vv[ok],uu[ok]]
            sel=vals>0
            canvas[yy[ok][sel],xx[ok][sel]]=vals[sel]
    return canvas,(float(minx),float(maxz),ppu)
