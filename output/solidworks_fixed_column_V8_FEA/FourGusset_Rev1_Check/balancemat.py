from pathlib import Path as P
import numpy as np,json,re
data={}
for k,a in dict(S1=[0.,0.,9.81],M2=[0.,2.94,9.81],X=[-9.81,0.,0.],Y=[0.,9.81,0.]).items():
 p=P('FG_'+k+('2' if k in 'XY' and P('FG_'+k+'2').exists() else ''))
 if not (p/'solved.txt').exists():continue
 src=next(p.glob('Recovery/*.OUT'),None) or next(p.glob('*.OUT'))
 txt=src.read_text(errors='replace')
 m=float(re.search(r'\|MASS\s+(\S+)',txt)[1])
 target=np.array(a)*m
 react=np.fromstring(re.search(r'Total React\.(.*)',txt)[1],sep=' ')[:3]
 err=np.linalg.norm(react-target)/np.linalg.norm(target)
 neg=np.linalg.norm(react+target)/np.linalg.norm(target)
 sign=1 if err<.005 else -1 if neg<.005 else 0
 data[k]=dict(mass_kg=m,request_reaction_N=target.tolist(),solver_reaction_N=react.tolist(),sign=sign,error=min(neg,err))
 print(k,data[k])
P('balancemat.json').write_text(json.dumps(data,indent=2))

