from pathlib import Path as P
import numpy as np, re,sys,json,runpy
from scipy.optimize import linear_sum_assignment
def compare(boxes,limit):
 ref={}
 for line in P('../../OpenFEA/fine/mesh.log').read_text().splitlines()[:47]:
  num,name,rest=line.split(maxsplit=2)
  if int(num) in (5,6):continue
  ref[int(num)]=(name,np.fromstring(rest.split(']')[0][1:],sep=' '),float(rest.split(']')[1]))
  i=int(num);bb=ref[i][1]
  if i==9:bb[2]=-2;bb[4]=190
  if 26<=i<=37:
   bb[[2,5]]-=2
   a=round(bb[[0,3]].mean());bb[[0,3]]+=np.sign(a)*{128:12,90:-10,58:-10,22:-6}.get(abs(a),0)
  ref[i]=(name,bb, {9:4202368.7743,10:1378365.50845}.get(i,41500 if i<=4 else ref[i][2]))
 assert len(ref)==len(boxes)==45
 D=np.max(abs(np.array(list(boxes.values()))[:,None,:]-np.array([r[1] for r in ref.values()])),axis=2)
 a,b=linear_sum_assignment(D)
 print('Bbox maximum deviation mm',D[a,b].max())
 assert D[a,b].max()<limit
 return {list(boxes)[i]:list(ref)[j] for i,j in zip(a,b)}
import sys
sys.path.insert(0,'../../OpenFEA/lib')
import gmsh as g, numpy as np
g.initialize()
g.option.setNumber('General.Terminal',0)
m=g.model
o=m.occ
v=o.importShapes('../Idealized_4G.step')
o.synchronize()
for d,t in v:print(t,m.getEntityName(d,t).split('/')[-1],np.round(o.getBoundingBox(d,t),2),round(o.getMass(d,t)))

boxes={t:o.getBoundingBox(d,t) for d,t in v}
expected=compare(boxes,0.03)
v.sort(key=lambda pair:expected[pair[1]])
