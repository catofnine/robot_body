import zipfile,xml.etree.ElementTree as ET,json,re
from pathlib import Path as P
A=P('Audit')
names=(A/'list.txt').read_text().splitlines()
def rows():
 with zipfile.ZipFile('../../V8_Manufacturing_BOM_2.xlsx') as f:
  def read(s):return ET.fromstring(f.read('xl/'+s+'.xml'))
  shared=[''.join(x.itertext()) for x in read('sharedStrings')] if 'xl/sharedStrings.xml' in f.namelist() else []
  for row in read('worksheets/sheet1').iterfind('.//{*}row'):
   data={}
   for c in row:
    col=re.sub(r'\d','',c.get('r'))
    val=c.findtext('{*}v','')
    if c.get('t')=='s':val=shared[int(val)]
    if c.get('t')=='inlineStr':val=''.join(c.itertext())
    data[col]=val
   yield data
if __name__=='__main__':
 out={}
 for r in rows():
  for n in names:
   if n in str(r):
    out[n]=r
    if n in [names[0],names[1],names[3],names[-1]]:print(r)
 print(len(out))
 (A/'BOM_P0.json').write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding='utf8')
