from pathlib import Path as P
import sys,json,hashlib,csv,datetime
p=P.cwd().resolve()
r=p.parents[1]
stage=r/'_staging'
A=p/'Audit'
base=json.loads((r/'Audit/4g_before.json').read_text('utf-8-sig'))
def stat(f):
 s=f.stat()
 assert not s.st_file_attributes&1024
 dt=datetime.datetime.fromtimestamp(s.st_mtime_ns//10**9,datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%S')+f'.{s.st_mtime_ns%10**9//100:07d}Z'
 return [hashlib.sha256(f.read_bytes()).hexdigest().upper(),str(bool(s.st_file_attributes&1)),dt]
print('roots',sorted(set(x[0] for x in base)))
assert len(base)==795 and not any('FEA' in x[0] or '..' in x[1] for x in base)
diff=[]
for d,f,*s in base:
 a=stat(r.parent/d/f)
 if a!=s:diff.append([d,f,s,a])
files={x[0]:x[-1] for x in list(csv.reader((r/'Audit/Parts_4G.csv').open(encoding='utf-8-sig')))[1:]}
assert len(files)==62
snap={'Parts_4G/'+k:stat(stage/'Parts_4G'/k) for k in files}
asm='Dual_Column_BackToBack_V8_4Gusset.SLDASM'
snap[asm]=stat(stage/asm)
err=[k for k,v in files.items() if snap['Parts_4G/'+k][0]!=v]
if snap[asm][0]!='674895AB2D1785CED08669C57D49B0A23B7DF7D42D3A1964598A666E79434EB2':err.append(asm)
first=A/'signed_before.json'
if not first.exists():first.write_text(json.dumps(snap,indent=2))
changed=[k for k,v in json.loads(first.read_text()).items() if v!=snap[k]]
result=dict(history=len(base),history_diff=diff,signed=len(snap),digest_errors=err,changed=changed,readonly=sum(v[1]=='True' for v in snap.values()))
print(str(result)[:650])
(A/('audit_'+sys.argv[1]+'.json')).write_text(json.dumps(result,indent=2))
assert not (diff or err or changed)

