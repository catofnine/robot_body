import numpy as np, json, re
from pathlib import Path
from scipy.sparse import coo_matrix
remote={11:(5,0,-20,1460),17:(2.8,-188,132,140),18:(2.8,188,132,140),21:(18.7,-480,-180,1020),24:(18.7,480,-180,1020),25:(2.5,0,145,1150)}
def fit(p,u,ref):
    a=p-p.mean(0)
    b=u-u.mean(0)
    w=np.linalg.solve(np.eye(3)*(a*a).sum()-a.T@a,np.cross(a,b).sum(0))
    return u.mean(0)+np.cross(w,ref-p.mean(0))
def moments(d,u):
    x=d['xyz']
    numer=np.zeros(3)
    denom=0.
    mass=0.
    for i in range(1,48):
        t=d[str(i)]
        p=x[t]
        rho=1 if i>=26 else 2700 if i in [15,16,25] else 2810 if i in [20,21,23,24] else 7850
        w=np.linalg.det(p[:,1:]-p[:,:1])/6*rho*1e-9
        v=u[t]
        numer+=w@v.mean(1)
        denom+=w@((v*v).sum((1,2))+(v.sum(1)**2).sum(1))/20
        mass+=w.sum()
    for i,(kg,*ref) in remote.items():
        f=d['f'+str(i)]
        du=fit(x[f],u[f],ref)
        numer+=kg*du
        denom+=kg*(du@du)
        mass+=kg
    return numer,denom,mass
def modes(folder):
    d=dict(np.load(folder/'mesh.npz'))
    x=d['xyz']
    rows=[]
    with (folder/'v8.frd').open() as f:
        for line in f:
            if line.startswith('  100CL'):hz=float(line[12:24])
            if not line.startswith(' -4  DISP'):continue
            for _ in range(4):next(f)
            u=np.zeros_like(x)
            for line in f:
                if line.startswith(' -3'):break
                u[int(line[3:13])]=[float(line[j:j+12]) for j in (13,25,37)]
            a,b,m=moments(d,u)
            print(folder,hz,a,b,m,100*a*a/b/m,flush=True)
            rows.append(dict(mode=len(rows)+1,hz=hz,period_s=1/hz,xyz_percent=(100*a*a/b/m).tolist(),mass_kg=m,modal_mass_kg=b))
            if len(rows)<=2:np.save(folder/f'mode{len(rows)}.npy',u)
    assert len(rows)==6
    (folder/'modes.json').write_text(json.dumps(rows,indent=2))
if __name__=='__main__':

    modes(Path('material'))
