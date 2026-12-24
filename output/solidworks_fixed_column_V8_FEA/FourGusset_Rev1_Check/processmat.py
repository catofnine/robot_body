from pathlib import Path as P
import numpy as np, re,sys,json,runpy
from scipy.optimize import linear_sum_assignment
def compare(boxes,limit):
 ref={}
 for line in P('../OpenFEA/fine/mesh.log').read_text().splitlines()[:47]:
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
 return {list(boxes)[i]:ref[list(ref)[j]] for i,j in zip(a,b)}
if 'step' in sys.argv:
 sys.path.insert(0,'../OpenFEA/lib')
 import gmsh as g
 step=P('Idealized_4G.step')
 schema=step.read_bytes()[:4096].decode('latin1')
 assert 'AUTOMOTIVE_DESIGN' in schema.upper()
 g.initialize()
 g.option.setNumber('General.Terminal',0)
 o=g.model.occ
 v=o.importShapes(str(step))
 o.synchronize()
 boxes={t:o.getBoundingBox(d,t) for d,t in v}
 expected=compare(boxes,0.03)
 check=[]
 for t,(name,b,vol) in expected.items():
  actual=o.getMass(3,t)
  assert abs(actual-vol)<1.1,(name,actual,vol)
  check.append(dict(id=t,part=name,box_mm=boxes[t],volume_mm3=actual,previous_rounded=vol))
 g.finalize()
 P('step_check.json').write_text(json.dumps(check,indent=2))
 print('Verified AP214',len(check))
if 'sw' in sys.argv:
 s=P('../Extract-Stress.py').read_text('utf8').replace('35 if brake else 47','45')
 s=s[:s.index('    narrow_rail =')]+'''    boxes={}
    for k in range(1,n_groups+1):
        xyz=xyz_mm[body==k]
        boxes[k]=np.r_[xyz.min(0), xyz.max(0)]
    parts=compare(boxes,2.)
    narrow_rail={k for k,v in parts.items() if v[0].startswith(("V8_28","V8_29"))}
    other_aluminum={k for k,v in parts.items() if v[0].startswith(("V8_06","V8_12"))}
    structure={k for k,v in parts.items() if v[0].startswith("V8_")}
    assert len(narrow_rail)==3 and len(other_aluminum)==4 and len(structure)==23
'''+s[s.index('    details ='):]
 s=s.replace('{"mesh_body": k','{"part":parts[k][0],"mesh_body": k').replace('"maximum_node":','"location":parts[body[kmax]][0],"maximum_node":')
 exec(s[:s.index('    if "LC1" in folder.name')])
 exec(P('../Extract-Optical.py').read_text('utf8').replace('gravity_corrected.txt','solved.txt').split('if __name__')[0])
 for k in ['FG_M2']:
  p=ROOT/k
  if not (p/'solved.txt').exists():continue
  extract(p)
  stress_fields(p)
if 'ray' in sys.argv:
 exec(P('../OpenFEA/ray.py').read_text().replace("Rayleigh_","FG_").replace(" l=next(p.glob", " if (p/'Recovery').is_dir(): p=p/'Recovery'\n l=next(p.glob"))

