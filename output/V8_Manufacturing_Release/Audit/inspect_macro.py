import olefile,re,math
from pathlib import Path
f=olefile.OleFileIO('../../mcp_server/McpBridgeDispatcher.swp')
def extract(b):
 p=b.rindex(b'\x01',0,b.index(b'Attribut')-2)+1
 out=b''
 while p<len(b):
  head=int.from_bytes(b[p:p+2],'little')
  end=p+(head&4095)+3;p+=2;chunk=bytearray()
  if head&32768==0:out+=b[p:end];p=end;continue
  while p<end:
   flags=b[p];p+=1
   for i in range(8):
    if p>=end:break
    if flags&(1<<i):
     token=int.from_bytes(b[p:p+2],'little');p+=2
     shift=16-max(4,(len(chunk)-1).bit_length());dist=1+(token>>shift)
     for _ in range(3+(token&((1<<shift)-1))):chunk.append(chunk[-dist])
    else:chunk.append(b[p]);p+=1
  out+=chunk
 return out.decode('ascii','replace').replace('\r','')
for mod in ['McpInbox','McpBridgeDispatcher1']:
 b=f.openstream('apc/The VBA Project/_VBA_Project/VBA/'+mod).read()
 s=extract(b)
 print(mod,len(s),[l for l in s.splitlines() if '.Main' in l or 'Sub Main' in l])
 if 'Dispatcher' in mod:
  import difflib
  print(list(difflib.unified_diff(Path('Audit/McpBridgeDispatcher_before_rev2.bas').read_text().splitlines(),s.splitlines()))[8:36])


