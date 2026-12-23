from pathlib import Path as P
s=P('audit_client.py').read_text('utf8')
s=s.replace("assert P(info['document_path'])==job/'FG_Review.SLDASM' and info['configuration']=='V8_FEA_Idealized' and info['needs_rebuild']==0","assert info.get('listener')=='FGRelease' and info['document_path']=='', 'Start FGRelease.ListenRelease from an empty SolidWorks session'")
s=s.replace("module='FGAudit'","module='FGRelease'")
s=s.replace("   result=await dispatch",'''   import csv
   deps=list(csv.reader((root/'Audit/Parts_4G.csv').open(encoding='utf-8-sig')))[1:]
   assert len(deps)==62 and all(sha(stage/'Parts_4G'/f)==v.lower() and sha(stage/'Parts'/f)==before.lower() for f,n,before,v in deps)
   result=await dispatch''')
s=s.replace("   assert P(result['document_path'])==dest","   assert result.get('listener')=='FGRelease' and P(result['document_path'])==dest")
P('release_mcp.py').write_text(s,encoding='utf8')
s=P('check4.py').read_text('utf8').replace("st/'Parts'","st/'Parts_4G'")
s=s.replace('out=[]',"""out=[]
for f,n,before,base in list(csv.reader((a/'Parts_4G.csv').open(encoding='utf-8-sig')))[1:]:
 assert sha(st/'Parts'/f)==before
 assert sha(st/'Parts_4G'/f)==base
verified=json.loads((a/'STEP_2_OCCT_Recheck.json').read_text())
assert len(verified['steps'])==31
for r in verified['steps']:
 assert sha(P(r['file']))==r['sha256'] and sha(st/'Parts_4G'/(r['part']+'.SLDPRT'))==r['native_v8_sha256']
""")
s=s.replace('if log.exists():',"if log.exists():").replace(" text=log.read_text('ascii')"," text=log.read_text('ascii').rsplit('REOPEN ',1)[1]\n assert text.startswith(str(st/'Dual_Column_BackToBack_V8_4Gusset.SLDASM')+' e=0 w=0 ')")
P('verify_release.py').write_text(s,encoding='utf8')
s=P('publish4.py').read_text('utf8').replace("assert sha(dst)!=sha(src) and sha(st/'FG_Source_Copy.SLDASM')==sha(src)","assert sha(dst)!=sha(src) and sha(st/'FG_Source_Copy.SLDASM')!=sha(src)")
s=s.replace('原装配和临时 FG_Source_Copy 均不得作为发图源。','引用目录为 _staging/Parts_4G，62 个文件与 V8 原始归档逐一同哈希。原 Parts 中重新写入的文件全部保留。原装配和临时 FG_Source_Copy 均不得作为发图源。')
s=s.replace('理论净重按归档 OCCT 体积','[OCCT 复读记录](Audit/STEP_2_OCCT_Recheck.csv)已逐件核验 B-rep 有效性、体积和包围盒。理论净重按 OCCT 体积')
P('publish_release.py').write_text(s,encoding='utf8')
