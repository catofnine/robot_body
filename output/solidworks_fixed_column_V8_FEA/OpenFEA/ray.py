from post import *
from scipy.spatial import cKDTree
import runpy
spec=runpy.run_path('../Extract-Optical.py')
d=dict(np.load('fine/mesh.npz'))
out={}
for axis,k in enumerate('XY'):
 p=Path('Rayleigh_'+k)
 l=next(p.glob('*.LCD'))
 n=int(np.fromfile(l,dtype='<i4',count=4)[3])
 a=np.memmap(l,mode='r',dtype=spec['TRANSLATION'],offset=880,shape=(n,))
 assert np.array_equal(a['node'],np.arange(1,n+1))
 u=a['xyz']
 r=np.linalg.norm(u,axis=1)
 log=next(p.glob('*.OUT')).read_text(errors='replace')
 node,val=re.search(r'MAXIMUM RESULTANT DISPLACEMENT\s+NODE\s+(\d+)\s+MAX\.\s+([\d.Ee+-]+)',log).groups()
 assert int(node)==r.argmax()+1 and abs(r.max()/float(val)-1)<1e-5
 x=np.memmap(next(p.glob('*.GEN')),mode='r',dtype=spec['COORDINATE'],offset=1032,shape=(n,))['xyz'].astype(float)*1000
 print(k,x.min(0),x.max(0),u.mean(0),r.max(),flush=True)
 if not axis:
  tree=cKDTree(x)
  dist,idx=tree.query(d['xyz'],k=14,workers=4)
  coeff=[]
  for s in range(0,len(idx),3000):
   h=slice(s,s+3000)
   A=np.ones((*idx[h].shape,4))
   A[:,:,1:]=x[idx[h]]-d['xyz'][h,None,:]
   w=1/(0.05+dist[h]**2)
   coeff.append(np.linalg.pinv(A*w[:,:,None],rcond=1e-5)[:,0,:]*w)
  c=np.vstack(coeff)
  np.save('swpoints.npy',x)
 else:assert np.allclose(x,np.load('swpoints.npy'))
 out[k]={'peak_mm':r.max()*1000,'node':int(node),'nodes':n}
 for name,v in [('nearest',u[idx[:,0]]),('affine',np.einsum('ij,ijk->ik',c,u[idx]))]:
  b,q,m=moments(d,v)
  f=np.sqrt(9.81*abs(b[axis])/q)/(2*np.pi)
  out[k][name]=dict(hz=f,kg_m=b.tolist(),kg_m2=q)
  print(name,b,q,f,flush=True)
 Path('ray.json').write_text(json.dumps(out,indent=2))
