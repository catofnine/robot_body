from pathlib import Path as P
import sys
A=P('Audit');src=A/'approved_plans';src.mkdir(exist_ok=True)
if '--cache' in sys.argv:
 for p in A.glob('*.plan'):(src/p.name).write_bytes(p.read_bytes())
for p in src.glob('*.plan'):
 path=A/p.name
 if path.exists():path.replace(path.with_suffix('.hold'))
 if not any(k in p.name for k in sys.argv[1:] if k[:1]!='-') and '--all' not in sys.argv:continue
 lines=p.read_text('utf8').splitlines()
 scale=5 if 'Column' in p.name else 2
 result=[];zh=[]
 for line in lines:
  a=line.split('|')
  if a[0] in ['L','C']:line=a[0]+'|'+'|'.join(str(round(float(v)*scale,5)) for v in a[1:])
  if a[0]=='T':
   # keep native text inside actual cells
   a[3]=str(round(float(a[3])*.91,5))
   line='|'.join(a)
   if not line.isascii():
    if '--proof' in sys.argv:continue
    zh.append(line);continue
  result.append(line)
 result+=zh
 path.write_text('\n'.join(result)+'\n',encoding='utf8')

