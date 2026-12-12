# Segmenta le facce delle tessere arcipelago in aree di terra e di mare
import cv2, numpy as np, glob, json, sys
from PIL import Image
SRC='/home/claude/src'
def tile_img(tex,half=0):
    im=np.array(Image.open(tex).convert('RGB'))
    H=im.shape[0]//2
    return im[:H] if half==0 else im[H:]
def segment(img, scale=0.5):
    img=cv2.resize(img,None,fx=scale,fy=scale,interpolation=cv2.INTER_AREA)
    r,g,b=[img[:,:,i].astype(int) for i in range(3)]
    mx=img.max(2).astype(int); mn=img.min(2).astype(int)
    white=(mn>175)&(mx-mn<60)
    sea=(b>r+25)&(g>r+15)&~white
    # esterno: bianco connesso al bordo
    h,w=white.shape
    ff=np.zeros((h+2,w+2),np.uint8); outside=np.zeros((h,w),np.uint8)
    wm=white.astype(np.uint8)
    n,lab=cv2.connectedComponents(wm,connectivity=4)
    border=set(lab[0,:])|set(lab[-1,:])|set(lab[:,0])|set(lab[:,-1]); border.discard(0)
    out=np.isin(lab,list(border)) & white
    land=~out & ~sea & ~white
    return img,out,sea,land,white
if __name__=='__main__':
    c=json.load(open(SRC+'/catalogo.json'))
    t=[e for e in c if e['nome']=='Map Tile '+sys.argv[1]][0]
    img,out,sea,land,white=segment(tile_img(t['tex']))
    vis=img.copy(); vis[out]=(80,0,80); vis[sea]=(0,90,200); vis[land]=(160,120,40); vis[white&~out]=(255,255,255)
    Image.fromarray(vis).save(SRC+'/prev/seg.png')
def components(mask,minarea):
    n,lab,st,cen=cv2.connectedComponentsWithStats(mask.astype(np.uint8),connectivity=4)
    return [(i,st[i,4],cen[i]) for i in range(1,n) if st[i,4]>=minarea],lab
