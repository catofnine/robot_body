from pathlib import Path as P
import asyncio,sys,json,time,hashlib,faulthandler
faulthandler.dump_traceback_later(25,exit=True)
print("Starting robot_cad STDIO",flush=True)
from mcp import ClientSession,StdioServerParameters
from mcp.client.stdio import stdio_client
root=P.cwd().resolve()
server=(root/'../../mcp_server').resolve()
job=(root/'../solidworks_fixed_column_V8_FEA/FourGusset_Check').resolve()
stage=root/'_staging'
dest=stage/'Dual_Column_BackToBack_V8_4Gusset.SLDASM'
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
async def call(client,tool,args):
 res=await client.call_tool(tool,arguments=args)
 if res.isError:raise RuntimeError(str(res.content))
 return res.structuredContent if res.structuredContent is not None else json.loads(res.content[0].text)
async def dispatch(client,**args):
 pulse=server/'mcp_bridge/outbox/listener.alive'
 for i in range(40):
  if 0<=time.time()-pulse.stat().st_mtime<1.5:break
  await asyncio.sleep(.15)
 else:raise RuntimeError('listener not ready')
 req=await call(client,'solidworks_dispatch',args)
 print(req,flush=True)
 assert req['state']=='queued'
 for i in range(240):
  await asyncio.sleep(1)
  ret=await call(client,'solidworks_result',dict(task_id=req['id']))
  if ret['state']=='waiting':continue
  print(ret,flush=True)
  (root/'Audit'/('4g_'+req['id']+'.json')).write_text(json.dumps(dict(request=req,result=ret),indent=2),encoding='utf8')
  assert req['id']==ret['id'] and ret['state']=='ok'
  return ret
 raise RuntimeError('No matching result')
async def main():
 cfg=StdioServerParameters(command=sys.executable,args=['-B',str(server/'cad_mcp_server.py')],cwd=str(server.parent),env={'PYTHONUTF8':'1','PYTHONDONTWRITEBYTECODE':'1'})
 async with stdio_client(cfg) as (r,w):
  async with ClientSession(r,w) as client:
   print("MCP: initialize",flush=True)
   init=await client.initialize()
   faulthandler.cancel_dump_traceback_later()
   print(init.serverInfo,flush=True)
   info=await dispatch(client,operation='assembly_status')
   if sys.argv[1:]!=['freeze']:return
   assert info.get('listener')=='FGRelease' and info['document_path']=='', 'Start FGRelease.ListenRelease from an empty SolidWorks session'
   assert not dest.exists() and not (stage/'FG_Source_Copy.SLDASM').exists()
   assert sha(stage/'Dual_Column_BackToBack_V8.SLDASM')=='59b459c4a0bd4a49711d836ed8e7a88b326360c3fca319c65ff5cef1adc1493f'
   p=job/'V8_FEA_4Gusset_Results.json'
   assert sha(p)==(job/'gates_passed.txt').read_text().strip()
   data=json.loads(p.read_text('utf8'))
   assert data['can_freeze'] and data['accepted_balance'] and all(data['gates'].values())
   import csv
   deps=list(csv.reader((root/'Audit/Parts_4G.csv').open(encoding='utf-8-sig')))[1:]
   assert len(deps)==62 and all(sha(stage/'Parts_4G'/f)==v.lower() and sha(stage/'Parts'/f)==before.lower() for f,n,before,v in deps)
   result=await dispatch(client,operation='run_macro',macro='McpBridgeDispatcher.swp',module='FGRelease',procedure='FreezeFour')
   assert result.get('listener')=='FGRelease' and P(result['document_path'])==dest and result['component_count']==83 and result['needs_rebuild']==0
asyncio.run(main())

