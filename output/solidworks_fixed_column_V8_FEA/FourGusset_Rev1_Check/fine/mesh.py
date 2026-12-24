from geo import *
parts,mapping=o.fragment(v[:1],v[1:])
o.synchronize()
mapping[4:4]=[[],[]]
print('fragments',len(parts),[(i+1,x) for i,x in enumerate(mapping) if len(x)!=1],flush=True)
g.option.setNumber('General.Terminal',1)
g.option.setNumber('General.Verbosity',2)
for key,val in [('MeshSizeMin',2.5),('MeshSizeMax',9),('MeshSizeExtendFromBoundary',0),('MeshSizeFromCurvature',10),('Algorithm3D',1),('Optimize',1)]:
 g.option.setNumber('Mesh.'+key,val)
m.mesh.generate(3)
ids,pts,_=m.mesh.getNodes()
xyz=np.zeros((max(ids)+1,3))
xyz[ids]=pts.reshape(-1,3)
data={'xyz':xyz}
for i,group in enumerate(mapping,1):
 cells=[m.mesh.getElementsByType(4,t)[1].reshape(-1,4) for dim,t in group]
 data[str(i)]=np.vstack(cells) if cells else np.empty((0,4),int)
for i in [11,17,18,21,24,25]:
 faces=[]
 for dim,t in m.getBoundary(mapping[i-1],oriented=False):
  if m.getType(dim,t)!='Plane': continue
  normal=m.getNormal(t,[0,0])
  center=o.getCenterOfMass(dim,t)
  if (i==11 and abs(center[2]-1340)<.01) or (i in (17,18) and abs(center[2]-65)<.01) or (i in (21,24) and abs(abs(center[0])-262)<.01) or (i==25 and normal[1]>.9 and abs(normal[2])>.2):
   faces.append((o.getMass(dim,t),t,center))
 print('remote',i,sorted(faces,reverse=True)[:2])
 data['f'+str(i)]=m.mesh.getNodes(2,max(faces)[1],True)[0]
print('nodes',len(ids))
np.savez('mesh.npz',**data)
