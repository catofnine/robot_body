import sys
sys.path.insert(0,'../lib')
import gmsh as g, numpy as np
g.initialize()
g.option.setNumber('General.Terminal',0)
m=g.model
o=m.occ
v=o.importShapes('Idealized.step')
o.synchronize()
for d,t in v:print(t,m.getEntityName(d,t).split('/')[-1],np.round(o.getBoundingBox(d,t),2),round(o.getMass(d,t)))
