import json,glob,os,re,sys
mod='/home/claude/src/mod/Mods'
files={}
for f in glob.glob(mod+'/*/*'):
    files[os.path.splitext(os.path.basename(f))[0]]=f
def loc(url):
    if not url: return None
    k=re.sub(r'[^A-Za-z0-9]','',url)
    return files.get(k, 'MANCA:'+url)
d=json.load(open(glob.glob(mod+'/Workshop/*.json')[0]))
out=[]
def walk(objs,path):
    for o in objs:
        e={'tipo':o['Name'],'nome':o.get('Nickname',''),'desc':o.get('Description','')[:200],'path':path,'guid':o.get('GUID'),
           'pos':[round(o['Transform'][k],2) for k in('posX','posY','posZ')],'rot':[round(o['Transform'][k],1) for k in('rotX','rotY','rotZ')],
           'scala':[round(o['Transform'][k],3) for k in('scaleX','scaleY','scaleZ')],
           'col':o.get('ColorDiffuse')}
        cm=o.get('CustomMesh')
        if cm: e['mesh']=loc(cm.get('MeshURL')); e['tex']=loc(cm.get('DiffuseURL')); e['norm']=loc(cm.get('NormalURL'))
        ci=o.get('CustomImage')
        if ci: e['img']=loc(ci.get('ImageURL')); e['img2']=loc(ci.get('ImageSecondaryURL'))
        if 'CustomDeck' in o:
            e['decks']={k:{'face':loc(v['FaceURL']),'back':loc(v['BackURL']),'w':v['NumWidth'],'h':v['NumHeight']} for k,v in o['CustomDeck'].items()}
        if 'CardID' in o: e['card']=o['CardID']
        if o.get('ChildObjects'): walk(o['ChildObjects'],path+'/'+(o.get('Nickname') or o['Name'])+'#figlio')
        if o.get('States'): e['stati']=len(o['States'])
        ca=o.get('CustomAssetbundle')
        if ca: e['ab']=loc(ca.get('AssetbundleURL'))
        out.append(e)
        if o.get('ContainedObjects'): walk(o['ContainedObjects'],path+'/'+(o.get('Nickname') or o['Name']))
        if o.get('ChildObjects'): walk(o['ChildObjects'],path+'/'+(o.get('Nickname') or o['Name'])+'#figlio')
        if o.get('States'):
            walk(list(o['States'].values()),path+'/'+(o.get('Nickname') or o['Name'])+'#stato')
walk(d['ObjectStates'],'')
json.dump(out,open('/home/claude/src/catalogo.json','w'),indent=1,ensure_ascii=False)
print(len(out), sum(1 for e in out if any(isinstance(v,str) and v.startswith('MANCA') for v in e.values())))
