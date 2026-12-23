from math import hypot,pi,tan,radians
import csv,json
from pathlib import Path as P
A=P('Audit')
g=json.loads((A/'features.json').read_text('utf8'))
base=g['V8_01_Unified_Base']['holes']
holes=g['V8_13_Unified_Flange_RevA']['holes'][:16]
def dist(x,y,a,b,c,d):
 return hypot(max(a-x,x-b,0),max(c-y,y-d,0))
def calc(option,k):
 obs=[];flags=[]
 front,rear={'现状':(110,110),'A':(110,110),'B':(98,106)}[option]
 for h in holes:
  i=int(h['id']);x,y=h['uv'];r=5 if i<=4 else 13.6
  j=next(int(v['id']) for v in base if v['uv']==[x,y])
  a=abs(x);b=abs(y);w=front if y<0 else rear
  if option=='A':
   if i<=4:a=80
   if i in [6,9]:a=140
   if i>=11:a=[80,48,16,16,48,80][i-11]
  if option=='B':
   if i<=4:a=75
   if i>=11:a=[75,45,15,15,45,75][i-11]
  d0=dist(a,b,w-5,w+5,80,140)-r
  dk=dist(a,b,w-5-k,w+5+k,80,140)-r
  wrap=dist(a,b,w-5-k,w+5+k,80,140+k)-r
  motor=dist(a,y,126,250,83,181)-r
  nx=a if x>0 else -a
  obs.append((nx,y,r))
  if dk<0:flags.append((i,round(dk,3)))
  yield [option,k,h['id'],f'{j:02}',x,y,nx,y,r*2,w,round(d0,3),round(dk,3),round(wrap,3),round(motor,3),'冲突' if dk<0 else '无交叠']
 gap=min(hypot(x-u,y-v)-r-s for i,(x,y,r) in enumerate(obs) for u,v,s in obs[:i])
 print(option,k,'冲突',flags,'孔边最小',round(gap,4),'后焊脚至电机座',126-rear-5-k)
 if option!='现状':assert not flags and gap>0 and 126-rear-5-k>0
with (A/'Weld_Clearance.csv').open('w',encoding='utf-8-sig',newline='') as f:
 w=csv.writer(f);w.writerow('方案,k,法兰孔,底座孔,当前X,当前Y,方案X,方案Y,校核直径,筋中心绝对X,距板本体,距双侧焊趾,保守包角净距,距V8_32平面包络,侧焊判定'.split(','))
 for o in ['现状','A','B']:
  for k in [6,8]:
   rows=list(calc(o,k));w.writerows(rows);print('最小焊距/包角/孔至电机',*[min(q[i] for q in rows) for i in [11,12,13]])
rho=7.85e-6;area=pi*5.1**2
for w,t,d,cone in [(370,20,20,0),(370,25,18,3.5),(360,25,18,3.5)]:
 delta=(520*(w*t-360*20)-12*area*(d-16+cone/3))*rho
 print(w,t,'增重',delta,'底板',29.1993069+delta,'自制合重',267.8753+delta)
print(5.1/tan(radians(59)),5.1/tan(radians(67.5)))

