import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
data=np.load('mesh.npz')
x=data['xyz']
remote={11:(5,0,-20,1460),17:(2.8,-188,132,140),18:(2.8,188,132,140),21:(18.7,-480,-180,1020),24:(18.7,480,-180,1020),25:(2.5,0,145,1150)}
mat={'steel':(210000,.3,7850),'al':(71700,.33,2810),'track':(69000,.33,2700),'link':(2100000,.3,1)}
def material(i):
 if i>=26:return 'link'
 if i in (15,16,25):return 'track'
 if i in (20,21,23,24):return 'al'
 return 'steel'
cells=np.vstack([data[str(i)] for i in range(1,48)]).astype(int)
a=np.repeat(cells[:,0],3)
b=cells[:,1:].flatten()
graph=coo_matrix((np.ones(len(a)),(a-1,b-1)),shape=(len(x)-1,len(x)-1))
n,groups=connected_components(graph,directed=False)
print('connected groups',n,np.bincount(groups),'cells',len(cells))
assert n==1
with open('v8.inp','w') as out:
 def line(*args): print(*args,sep=',',file=out)
 def nodeset(name,nodes):
  line('*NSET','NSET='+name)
  for k in range(0,len(nodes),12):line(*nodes[k:k+12])
 line('*NODE')
 for i,p in enumerate(x[1:],1):line(i,*['%.10g'%v for v in p])
 for i,(_,xx,y,z) in remote.items():line(len(x)+i,xx,y,z)
 for name,(E,nu,rho) in mat.items():
  line('*MATERIAL','NAME='+name)
  line('*ELASTIC')
  line(E,nu)
  line('*DENSITY')
  line('%.8e' % (rho*1e-12))
 eid=0
 total=0
 for i in range(1,48):
  t=data[str(i)]
  if not len(t):continue
  coords=x[t]
  vol=np.linalg.det(coords[:,1:]-coords[:,:1])/6
  assert min(vol)>0
  total+=vol.sum()*mat[material(i)][2]*1e-9
  line('*ELEMENT','TYPE=C3D4','ELSET=P'+str(i))
  np.savetxt(out,np.column_stack((np.arange(eid+1,eid+1+len(t)),t)),fmt='%d',delimiter=',')
  eid+=len(t)
  line('*SOLID SECTION','ELSET=P'+str(i),'MATERIAL='+material(i))
 print('structural kg',total)
 for i,(mass,*p) in remote.items():
  nodeset('F'+str(i),data['f'+str(i)])
  line('*RIGID BODY','NSET=F'+str(i),'REF NODE='+str(len(x)+i))
  line('*ELEMENT','TYPE=MASS','ELSET=M'+str(i))
  line(eid+i,len(x)+i)
  line('*MASS','ELSET=M'+str(i))
  line('%.8e' % (mass/1000))
 for i in range(26,38):
  ids=np.unique(data[str(i)])
  fixed=ids[x[ids,2]<-3.999]
  assert len(fixed)>2
  nodeset('BASE'+str(i),fixed)
 line('*BOUNDARY')
 for i in range(26,38):line('BASE'+str(i),1,3)
 line('*STEP')
 line('*FREQUENCY','STORAGE=YES')
 line(6)
 line('*NODE FILE')
 line('U')
 line('*END STEP')
