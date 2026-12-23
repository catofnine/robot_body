"""Offline in-process client of the local FastMCP registry. No network, no COM."""
import sys,json,time,hashlib,csv
from pathlib import Path as P
root=P.cwd().resolve()
server=(root/'../../mcp_server').resolve()
stage=root/'_staging'
dest=stage/'Dual_Column_BackToBack_V8_4Gusset.SLDASM'
job=(root/'../solidworks_fixed_column_V8_FEA/FourGusset_Check').resolve()
sys.path.insert(0,str(server))
from cad_mcp_server import SERVICE
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
def direct(tool,**arguments):
 request=SERVICE.call_tool(tool,arguments)
 try:request.send(None)
 except StopIteration as result:
  r=result.value
  if isinstance(r,tuple):r=r[1]
  if isinstance(r,list):r=json.loads(r[0].text)
  return r
 else:
  request.close()
  raise RuntimeError('Asynchronous implementation requires STDIO')
def submit(**args):
 pulse=server/'mcp_bridge/outbox/listener.alive'
 assert 0<=time.time()-pulse.stat().st_mtime<2
 assert (root/'Audit/FourGusset_Save.log').read_text().strip().endswith('READY FGRelease')
 req=direct('solidworks_dispatch',**args)
 print(req,flush=True)
 assert req['state']=='queued'
 for i in range(180):
  time.sleep(1)
  r=direct('solidworks_result',task_id=req['id'])
  if r['state']=='waiting':continue
  print(r,flush=True)
  (root/'Audit'/('4g_'+req['id']+'.json')).write_text(json.dumps(dict(request=req,result=r),indent=2))
  assert r['state']=='ok' and r['id']==req['id'] and r['listener']=='FGRelease'
  return r
 raise TimeoutError(req['id'])
if __name__=='__main__':
 assert not dest.exists() and not (stage/'FG_Source_Copy.SLDASM').exists()
 assert sha(stage/'Dual_Column_BackToBack_V8.SLDASM')=='59b459c4a0bd4a49711d836ed8e7a88b326360c3fca319c65ff5cef1adc1493f'
 p=job/'V8_FEA_4Gusset_Results.json'
 assert sha(p)==(job/'gates_passed.txt').read_text().strip()
 d=json.loads(p.read_text('utf8'))
 assert d['can_freeze'] and d['accepted_balance'] and all(d['gates'].values())
 deps=list(csv.reader((root/'Audit/Parts_4G.csv').open(encoding='utf-8-sig')))[1:]
 assert len(deps)==62 and all(sha(stage/'Parts_4G'/f)==v.lower() and sha(stage/'Parts'/f)==before.lower() for f,n,before,v in deps)
 info=submit(operation='assembly_status')
 assert info['document_path']==''
 if sys.argv[1:]==['freeze']:
  result=submit(operation='run_macro',macro='McpBridgeDispatcher.swp',module='FGRelease',procedure='FreezeFour')
  assert P(result['document_path'])==dest and result['needs_rebuild']==0 and result['component_count']==83
