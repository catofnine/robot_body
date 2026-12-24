import subprocess as sp,sys,os
from pathlib import Path as P
os.environ['OMP_NUM_THREADS']='2'
for cmd,log in [([sys.executable,'-B','deck.py'],'deck.log'),([str(P('../OpenFEA/calculix_2.24_4win/ccx_i4_static.exe').resolve()),'v8'],'solve.log')]:
 with open('material/'+log,'w') as f:sp.run(cmd,cwd='material',check=True,stdout=f,stderr=sp.STDOUT)
from postmat import modes
modes(P('material'))

import rendermat
