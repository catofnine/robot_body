from pathlib import Path as P
import hashlib,json,csv,datetime
A=P('Audit');r=P('../../_staging')
before=json.loads((A/'signed_before.json').read_text())
with (A/'P0_signed_delta.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f);w.writerow(['文件','原SHA256','现在SHA256','原修改时间UTC','现修改时间UTC','原只读','现只读','结果'])
 for k,(sha,ro,t) in before.items():
  p=r/k;s=p.stat()
  tm=datetime.datetime.fromtimestamp(s.st_mtime_ns//10**9,datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%S')+f'.{s.st_mtime_ns%10**9//100:07d}Z'
  actual=hashlib.sha256(p.read_bytes()).hexdigest().upper()
  cur=str(bool(s.st_file_attributes&1))
  changed=(sha,ro,t)!=(actual,cur,tm)
  w.writerow([k,sha,actual,t,tm,ro,cur,'🔴 差异' if changed else '一致'])
  if changed:print('🔴',p.name,tm)

