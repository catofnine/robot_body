from pathlib import Path as P
import re,csv
A=P('Audit')
with (A/'DWG_Notes.csv').open('w',encoding='utf-8-sig',newline='') as out:
 w=csv.writer(out);w.writerow(['DWG','完整代号','材质','水印','孔位索引','投影标注','技术要求代号'])
 for f in sorted(P('DWG').glob('*_SW.dwg')):
  raw=f.read_bytes()
  txt=[]
  for i in range(8):
   b=(int.from_bytes(raw,'big')<<i).to_bytes(len(raw)+1,'big')
   s=re.sub(rb'\\U\+([0-9A-F]{4})',lambda m:chr(int(m[1],16)).encode('gbk','replace'),b).decode('gbk','ignore')
   txt.append(s)
  s='\n'.join(txt);name=f.stem[:-3]
  checks=[name in s,'Q355B' in s,'询价评审版，待回签后方可下料' in s,sum('N'+str(i).zfill(2)+'    ' in s for i in range(1,69)),'第一角' in s,all(t in s for t in ('1804-m','1184-K','19804-B'))]
  print(name,*checks);w.writerow([f.name,*checks])
