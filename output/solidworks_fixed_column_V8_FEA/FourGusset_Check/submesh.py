from pathlib import Path as P
import numpy as np
prev=P('../OpenFEA')
for tag in ['fine']:
 dest=P(tag)
 dest.mkdir(exist_ok=True)
 d=dict(np.load(prev/tag/'mesh.npz'))
 for i,vol in [('5',15302.51438),('6',6177.46181)]:
  x=d['xyz'][d[i]]
  q=np.linalg.det(x[:,1:]-x[:,:1]).sum()/6
  print(i,q,x.min((0,1)),x.max((0,1)))
  assert abs(q-vol)<0.1
  d[i]=d[i][:0]
 used=np.unique(np.concatenate([d[str(i)].ravel() for i in range(1,48)]))
 ren=np.zeros(len(d['xyz']),dtype=np.int64)
 ren[used]=np.arange(1,len(used)+1)
 for k in d:
  if k!='xyz':
   d[k]=ren[d[k]]
   assert np.all(d[k]>0)
 d['xyz']=d['xyz'][np.r_[0,used]]
 np.savez(dest/'mesh.npz',**d)
 code=(prev/tag/'deck.py').read_text().replace('  coords=x[t]','  if not len(t):continue\n  coords=x[t]')
 (dest/'deck.py').write_text(code)
P('post.py').write_text((prev/'post.py').read_text().replace("    modes(Path('.'))",''))

