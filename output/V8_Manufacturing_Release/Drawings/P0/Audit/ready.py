from pathlib import Path as P
import json
A=P('Audit')
data=json.loads((A/'features.json').read_text('utf8'))
def val(x):return ('%g'%x)
for p in A.glob('*.plan'):
 n=p.stem;hs=data[n]['holes']
 text=p.read_text('utf8').splitlines()
 assert all('P0 TEST' not in l for l in text)
 if hs:
  col='Column' in n;top='27_Top' in n
  for i,h in enumerate(hs):
   axis=h['axis'];xyz=list(map(val,h['uv']));xyz.insert(axis,'-')
   pr=h['profile'];ds=[d for z,d in pr]
   if col:
    x=395+210*(i//34);y=501-9.95*(i%34)
    s='N'+h['id']+'    '+ 'XYZ'[axis]+'    '+'     '.join(k+' '+v for k,v in zip('XYZ',xyz) if v!='-')+'     D '+val(min(ds))+'     '+val(pr[0][0])+' to '+val(pr[-1][0])
   else:
    x,y=(260,249-7.15*i) if top else (366,370-7.63*i)
    s='N'+h['id']+'    X '+xyz[0]+'    Y '+xyz[1]+'    D '+val(min(ds))+'    H '+val(pr[-1][0]-pr[0][0])+('    CSK '+val(max(ds)) if max(ds)>min(ds) else '')
   text.append(f'T|{x}|{y}|2.1|{s}')
 for i,l in enumerate(text):
  if 'DRAFT /' in l:
   a=l.split('|');a[1]=str(float(a[1])-15);a[3]='2.22';text[i]='|'.join(a)
 p.write_text('\n'.join(text)+'\n',encoding='utf8')
print('Ready',len(list(A.glob('*.plan'))))

