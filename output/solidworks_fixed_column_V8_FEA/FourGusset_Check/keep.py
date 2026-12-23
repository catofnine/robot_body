from pathlib import Path as P
import shutil,time,os
for case in ['FG_S1','FG_S2','FG_X2','FG_Y2']:
 d=P(case)
 t=time.time()
 if case=='FG_Y2' and (P('FG_Y')/'solved.txt').exists() and any(P('FG_Y/Recovery').glob('*.LCD')):break
 while time.time()-t<1200:
  if d.is_dir():
   dst=d/'Recovery'
   dst.mkdir(exist_ok=True)
   for ext in ('GEN','LCD','STE','OUT','NOD'):
    for f in d.glob('*.'+ext):
     q=dst/f.name
     try:
      st=f.stat()
      if st.st_size and (not q.exists() or q.stat().st_mtime_ns!=st.st_mtime_ns or q.stat().st_size!=st.st_size):
       temp=q.with_suffix('.'+ext+'.part')
       shutil.copy2(f,temp)
       os.replace(temp,q)
     except OSError:pass
   if (d/'solved.txt').exists() and all(any(dst.glob('*.'+ext)) for ext in ('GEN','LCD','STE','OUT')):
    print(case,'complete',flush=True);break
   if (d/'solved.txt').exists() and time.time()-(d/'solved.txt').stat().st_mtime>15:break
  time.sleep(.65)
