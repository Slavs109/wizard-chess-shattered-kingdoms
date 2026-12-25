"""Minimal glTF 2.0 binary writer: skinned or static meshes, animations."""
import json, struct, numpy as np
class GLB:
    def __init__(s): s.b=bytearray(); s.j={'asset':{'version':'2.0','generator':'wizard-chess tools/art'},'scene':0,'scenes':[{'nodes':[]}],'nodes':[],'meshes':[],'accessors':[],'bufferViews':[],'buffers':[{}],'materials':[]}
    def acc(s,a,type,ct,mm=False,target=None,norm=False):
        a=np.ascontiguousarray(a); 
        while len(s.b)%4: s.b.append(0)
        v={'buffer':0,'byteOffset':len(s.b),'byteLength':a.nbytes}
        if target: v['target']=target
        s.b+=a.tobytes(); s.j['bufferViews'].append(v); c={'bufferView':len(s.j['bufferViews'])-1,'componentType':ct,'count':len(a),'type':type}
        if norm: c['normalized']=True
        if mm: f=a.reshape(len(a),-1); c['min']=[float(q) for q in f.min(0)]; c['max']=[float(q) for q in f.max(0)]
        s.j['accessors'].append(c); return len(s.j['accessors'])-1
    def material(s,name): s.j['materials'].append({'name':name,'pbrMetallicRoughness':{'metallicFactor':0}}); return len(s.j['materials'])-1
    def prim(s,pos,nrm,idx,uv=None,uv2=None,tan=None,col=None,joints=None,weights=None,mat=0):
        A={'POSITION':s.acc(pos.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':s.acc(nrm.astype('<f4'),'VEC3',5126,False,34962)}
        if tan is not None: A['TANGENT']=s.acc(tan.astype('<f4'),'VEC4',5126,False,34962)
        if uv is not None: A['TEXCOORD_0']=s.acc(uv.astype('<f4'),'VEC2',5126,False,34962)
        if uv2 is not None: A['TEXCOORD_1']=s.acc(uv2.astype('<f4'),'VEC2',5126,False,34962)
        if col is not None: A['COLOR_0']=s.acc((np.clip(col,0,1)*255).round().astype('u1'),'VEC4',5121,False,34962,True)
        if joints is not None: A['JOINTS_0']=s.acc(joints.astype('u1'),'VEC4',5121,False,34962); A['WEIGHTS_0']=s.acc(weights.astype('<f4'),'VEC4',5126,False,34962)
        return {'attributes':A,'indices':s.acc(idx.astype('<u4').ravel(),'SCALAR',5125,False,34963),'material':mat}
    def node(s,**k): s.j['nodes'].append(k); return len(s.j['nodes'])-1
    def mesh(s,name,prims): s.j['meshes'].append({'name':name,'primitives':prims}); return len(s.j['meshes'])-1
    def anim(s,name,times,rots,trans):
        t=s.acc(times.astype('<f4'),'SCALAR',5126,True); sm=[];ch=[]
        for node,q in rots.items(): sm.append({'input':t,'output':s.acc(q.astype('<f4'),'VEC4',5126),'interpolation':'LINEAR'}); ch.append({'sampler':len(sm)-1,'target':{'node':node,'path':'rotation'}})
        for node,q in trans.items(): sm.append({'input':t,'output':s.acc(q.astype('<f4'),'VEC3',5126),'interpolation':'LINEAR'}); ch.append({'sampler':len(sm)-1,'target':{'node':node,'path':'translation'}})
        s.j.setdefault('animations',[]).append({'name':name,'samplers':sm,'channels':ch})
    def save(s,p):
        while len(s.b)%4: s.b.append(0)
        s.j['buffers'][0]['byteLength']=len(s.b); j=json.dumps(s.j,separators=(',',':')).encode(); j+=b' '*(-len(j)%4)
        open(p,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(j)+len(s.b))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(s.b),b'BIN\0')+s.b)
