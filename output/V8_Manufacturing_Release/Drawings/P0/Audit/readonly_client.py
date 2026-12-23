from pathlib import Path as P
import time,sys,json,subprocess
root=P.cwd().resolve()
server=(root/'../../../../mcp_server').resolve()
A=root/'Audit'
sys.path.insert(0,str(server))
from cad_mcp_server import SERVICE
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
 assert 0<=time.time()-pulse.stat().st_mtime<2.5
 assert args['operation']=='assembly_status' or 'READY P0ReadOnly' in (A/'readonly.log').read_text(errors='ignore')
 req=direct('solidworks_dispatch',**args)
 print(req,flush=True)
 assert req['state']=='queued'
 for i in range(1800):
  time.sleep(1)
  r=direct('solidworks_result',task_id=req['id'])
  if r['state']=='waiting':continue
  print(r,flush=True)
  (A/('P0_'+req['id']+'.json')).write_text(json.dumps(dict(request=req,result=r),indent=2))
  assert r['state']=='ok' and r['id']==req['id'] and (args['operation']=='assembly_status' or r['listener']=='P0ReadOnly')
  return r
 raise TimeoutError(req['id'])
def measure():
 out={}
 for name in (A/'list.txt').read_text().splitlines():
  f=A/(name+'.step')
  if not f.is_file():print('missing',name); continue
  try:v=direct('cad_measure_step',file_path=str(f))
  except Exception as exc:
   print(str(exc)[:200])
   v=json.loads(subprocess.check_output(['node',str(server/'occt_worker.cjs')],input=json.dumps(dict(operation='inspect',file=str(f))).encode()))
  print(name,v['kernel'],v['size_mm'],v['volume_mm3'])
  out[name]=v
 (A/'wasm.json').write_text(json.dumps(out,indent=2))
if __name__=='__main__':
 op=sys.argv[1]
 if op=='measure':measure()
 elif op=='status':submit(operation='assembly_status')
 elif op in ['InspectParts','DrawParts']:
  if op=='InspectParts':
   x=submit(operation='assembly_status')
   assert P(x['document_path'])==(root/'../../_staging/Dual_Column_BackToBack_V8_4Gusset.SLDASM').resolve()
  submit(operation='run_macro',macro='McpBridgeDispatcher.swp',module='P0ReadOnly',procedure=op)
  if op=='InspectParts':measure()


