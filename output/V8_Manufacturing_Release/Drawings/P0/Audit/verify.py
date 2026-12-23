from pathlib import Path as P
import pymupdf as pdf, json,csv,hashlib
from PIL import Image
a=P('Audit')
src=json.loads((a/'Source_RO.json').read_text())
log=(a/'readonly.log').read_text(encoding='gbk',errors='replace') if (a/'readonly.log').exists() else ''
rows=[]
for f in sorted(P('To_Gemini_P0_Drawings').glob('*.pdf')):
 d=pdf.open(f);page=d[0];s=page.get_text()
 assert 'DRAFT' in s and 'GB/T 1804-m' in s and '第一角' in s
 with Image.open(f.with_suffix('.png')) as img:
  dpi=img.info['dpi'][0]
  assert dpi>=200
  img.verify()
 name=f.stem.removesuffix('_VEC')
 assert name in s
 if name.startswith('P0_'):
  rows.append([name,'工艺图',len(page.get_drawings()),round(dpi),'-','-','-'])
  continue
 assert (name+'.SLDPRT') in src
 ok='DONE '+name in log
 sw=a/'SW_Check'/(name+'_SW.pdf')
 state='仅审图版'
 if sw.exists():
  try:
   with pdf.open(sw) as trial:
    t=trial[0].get_text()
    state='文字可提取' if 'DRAFT' in t and name in t else '中文打印需复核'
  except Exception:state='原生试印失败'
 rows.append([name,'零件',len(page.get_drawings()),round(dpi),ok,'完成' if 'DWG\\'+name+'_SW.dwg saved=True e=0' in log else '待完成',state])
assert len(rows)==12
with (a/'P0_quality.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f);w.writerow(['图号','用途','PDF矢量路径组','DPI','原生保存完成','DWG','原生试印检查']);w.writerows(rows)
print('12 PDFs and PNGs OK.',sum(x[4]==True for x in rows),'SW done')

