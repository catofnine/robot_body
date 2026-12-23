from pathlib import Path as P
import subprocess as sp,sys,os
exec(P('submesh.py').read_text().split(' code=')[0].replace("['fine']","['coarse']").replace("prev/tag/","prev/"))
P('coarse/deck.py').write_text(P('fine/deck.py').read_text())
sp.run([sys.executable,'-B','deck.py'],cwd='coarse',check=True)
exe=P('../OpenFEA/calculix_2.24_4win/ccx_i4_static.exe').resolve()
os.environ['OMP_NUM_THREADS']='2'
with P('coarse/solve.log').open('w') as log:sp.run([str(exe),'v8'],stdout=log,stderr=sp.STDOUT,cwd='coarse',check=True)
from post import modes
modes(P('coarse'))
