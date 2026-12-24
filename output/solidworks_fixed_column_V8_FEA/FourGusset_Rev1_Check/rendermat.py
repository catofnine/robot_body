from postmat import *
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.collections import PolyCollection
from matplotlib.colors import Normalize
folder=Path('material')
d=dict(np.load(folder/'mesh.npz'))
x=d['xyz']
t=np.vstack([d[str(i)] for i in range(1,48)]).astype(int)
tri=np.sort(np.vstack([t[:,j] for j in ((0,1,2),(0,1,3),(0,2,3),(1,2,3))]),axis=1)
faces,count=np.unique(tri,axis=0,return_counts=True)
f=faces[count==1]
results=json.loads((folder/'modes.json').read_text())
def project(ax,points,ang,col):
    a=np.deg2rad(ang)
    b=np.deg2rad(12)
    side=np.array([np.cos(a),np.sin(a),0])
    eye=np.array([np.sin(a)*np.cos(b),-np.cos(a)*np.cos(b),np.sin(b)])
    matrix=np.array([side,np.cross(eye,side),eye])
    p=points@matrix.T
    order=p[f,2].mean(1).argsort()
    poly=PolyCollection(p[f[order],:2],array=col[f[order]].mean(1),cmap='turbo',norm=Normalize(0,1),edgecolors='face',linewidths=.18)
    ax.add_collection(poly)
    ax.set(xlim=(-440,440),ylim=(-135,1510),aspect='equal')
    ax.axis('off')
    return poly
for j in [1]:
    u=np.load(folder/f'mode{j}.npy')
    u/=np.linalg.norm(u,axis=1).max()
    mag=np.linalg.norm(u,axis=1)
    fig,axs=plt.subplots(1,2,figsize=(10,10))
    fig.subplots_adjust(left=.03,right=.89,top=.88,bottom=.1,wspace=.03)
    for ax,ang in zip(axs,[32,90 if j==1 else 0]):
        poly=project(ax,x+90*u,ang,mag)
        ax.set_title('Isometric view' if ang==32 else ('Side view' if ang==90 else 'Front view'))
    fig.colorbar(poly,cax=fig.add_axes([.91,.25,.018,.48]),label='Normalized displacement magnitude')
    fig.suptitle('V8 Rev1  DRAFT / Four gussets   /   Mode %d     %.3f Hz'%(j,results[j-1]['hz']),fontsize=21,y=.96)
    fig.text(.5,.052,'CalculiX 2.24   |   538,984 C3D4 elements   |   Mode shape scaled to 90 mm for display',ha='center')
    fig.text(.5,.026,'Idealized fixed supports and rigid remote masses   |   Relative amplitude only',ha='center')
    fig.savefig('FEA_4Gusset_Rev1_Mode%d.png'%j,dpi=220)
    plt.close(fig)

