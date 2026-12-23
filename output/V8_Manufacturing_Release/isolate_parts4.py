from stage import *
a=P('Audit')
st=P('_staging')
fea=P('../solidworks_fixed_column_V8_FEA/FourGusset_Check')
assert sha(st/'Dual_Column_BackToBack_V8.SLDASM')=='59B459C4A0BD4A49711D836ED8E7A88B326360C3FCA319C65FF5CEF1ADC1493F'
j=fea/'V8_FEA_4Gusset_Results.json'
report=json.loads(j.read_text('utf8'))
assert report['can_freeze'] and report['accepted_balance'] and all(report['gates'].values()) and sha(j).lower()==(fea/'gates_passed.txt').read_text().strip()
deps=json.loads(P('inventory.json').read_text())
assert len(deps)==62
assert not (st/'Dual_Column_BackToBack_V8_4Gusset.SLDASM').exists()
clean=st/'Parts_4G'
assert not clean.is_symlink()
clean.mkdir(exist_ok=True)
assert clean.resolve().parent==st.resolve()
baseline=json.loads((a/'4g_before.json').read_text('utf8'))
known={(row[0],row[1]):row[2].upper() for row in baseline}
manifest=[]
for k,n,_,_ in deps:
 p=P('Parts')/(k+'.SLDPRT')
 src=v/p
 dst=clean/p.name
 assert sha(src)==known[v.name,str(p)]
 if not dst.exists():shutil.copyfile(src,dst)
 assert sha(src)==sha(dst)
 manifest.append([p.name,n,sha(st/p),sha(dst)])
assert len(list(clean.glob('*.SLDPRT')))==62
with (a/'Parts_4G.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f)
 w.writerow(['零件文件','含压缩实例数','现场暂存 SHA256','归档与制造副本 SHA256'])
 w.writerows(manifest)
print('baseline-identical parts',len(manifest),'staging changed',sum(x[2]!=x[3] for x in manifest))
