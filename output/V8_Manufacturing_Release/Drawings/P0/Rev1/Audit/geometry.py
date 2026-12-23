import numpy as np,json,csv,itertools,math,collections,re
from pathlib import Path as P
from bom import A,names
from sheet import fmt,num,bom
def pt(v):return tuple(np.round(v,5))
def readstep(n):
 # Native export only. Analytic edge curves and circle limits, no tessellation.
 s=(P('../Audit')/(n+'.step')).read_text('latin1')
 assert 'AUTOMOTIVE_DESIGN' in s.upper()
 ents={int(i):(t,v) for i,t,v in re.findall(r'#(\d+)\s*=\s*(\w+)\s*\((.*?)\)\s*;',s,re.S)}
 def ids(j):return list(map(int,re.findall(r'#(\d+)',ents[j][1])))
 def vec(j):return np.array(list(map(float,ents[j][1].split('(')[-1].split(')')[0].split(','))))
 def vertex(j):return vec(ids(j)[0])
 edges=[]
 for i,(typ,q) in ents.items():
  if typ!='EDGE_CURVE':continue
  h,k,g=ids(i); a=vertex(h);b=vertex(k)
  if ents[g][0]=='LINE':edges.append(('L',a,b));continue
  if ents[g][0]!='CIRCLE':raise ValueError((i,ents[g]))
  center,ax,ref=ids(ids(g)[0]);u=vec(center);z=vec(ax)
  r=float(ents[g][1].split(',')[-1]);z=z if q.strip().endswith('.T.') else -z
  e=(a-u)/r;t=np.cross(z,e)
  beta=math.atan2(np.dot(b-u,t),np.dot(b-u,e))%(2*math.pi)
  if np.linalg.norm(a-b)<1e-5:beta=2*math.pi
  mid=u+r*(e*math.cos(beta/2)+t*math.sin(beta/2))
  edges.append(('C',a,b,u,z,r,beta,mid))
 return edges
def edges_for(n):
 edges=[];vol=0;unknown=0
 for line in (P('../Audit')/(n+'.brep.txt')).read_text().splitlines():
  q,*values=line.split('|')
  if q=='VOL':vol+=float(values[0]);continue
  if q in ('CY','CO'):continue
  if q=='OTHER':unknown+=1;continue
  v=np.array(list(map(float,values)))*1000
  if q=='L':edges.append((q,v[:3],v[3:6]))
  if q=='C':edges.append((q,v[7:10],v[10:13],v[:3],v[3:6]/1000,v[6],abs(v[14]-v[13])/1000,v[-3:]))
 if not edges or unknown:edges=readstep(n)
 else:edges=[e for e in edges if e[0]=='L']+[e for e in readstep(n) if e[0]=='C']
 return edges,vol
def circles(edges):
 cs=collections.defaultdict(float)
 for e in edges:
  if e[0]=='L':continue
  _,a,b,o,z,r,beta,mid=e
  axis=int(np.argmax(abs(z)))
  assert abs(abs(z[axis])-1)<1e-5
  cs[(axis,pt(o),round(2*r,4))]+=beta
 return cs
def extract(edges):
 g=collections.defaultdict(list);arcs=[]
 for (axis,o,d),angle in circles(edges).items():
  if angle<6.282:arcs.append((axis,o,d,angle));continue
  uv=tuple(o[k] for k in range(3) if k!=axis)
  g[axis,uv].append((o[axis],d))
 holes=[]
 for (axis,uv),zds in sorted(g.items()):
  zds=sorted(set(zds))
  holes.append(dict(axis=axis,uv=uv,profile=zds))
 return holes,arcs
def pose():
 out={}
 for line in (A/'pose.txt').read_text().splitlines():
  f,*x=line.split('|');n=P(f).stem
  if n not in names:continue
  a=np.array(list(map(float,x)));assert abs(a[12]-1)<1e-6 and n not in out
  out[n]=(a[:9].reshape(3,3),a[9:12]*1e3)
 assert len(out)==9
 return out
if __name__=='__main__':
 for n in names:
  ed,v=edges_for(n);hs,ar=extract(ed)
  print(n,len(ed),round(v,3),len(hs),'arcs',len(ar))
  print(collections.Counter((h['axis'],str(h['profile'])) for h in hs).most_common(15))
  if ar:print(ar[:3])
 print('L and R',list(pose()[x] for x in names[1:3]))


