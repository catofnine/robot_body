from geometry import *
def diam(h):return min(v for z,v in h['profile'])
def tip(h):return max(v for z,v in h['profile'])
def length(h):return max(v[0] for v in h['profile'])-min(v[0] for v in h['profile'])
def holetext(h):
 z=h['profile']
 return ' / '.join('Ø'+num(d)+'@'+num(x) for x,d in z)
def sort_holes(hs):
 hs.sort(key=lambda h:(-h['axis'],diam(h),tip(h),h['uv'][1],h['uv'][0],h['profile'][0][0]))
 for i,h in enumerate(hs,1):h['id']=str(i).zfill(2)
 return hs
def review():
 poses=pose()
 geom=json.loads((A/'wasm.json').read_text())
 old={r['part']:r for r in csv.DictReader(open('../../Audit/STEP_2_OCCT_Recheck.csv',encoding='utf-8-sig'))}
 log={}
 for n in names:
  ed,v=edges_for(n)
  hs,arcs=extract(ed);sort_holes(hs)
  g=geom[n];sz=np.round(g['size_mm'],5);volume=g['volume_mm3'];o=old[n];err=[]
  if max(abs(np.array(json.loads(o['size_mm']))-sz))>.001 or abs(float(o['volume_mm3'])-volume)>.1:err.append('STEP_2 历史记录与本次 B-rep 不符')
  if abs(v-volume)>.1:err.append('原生体积与 OCCT 差异 > 0.1 mm³')
  if abs(volume*7.85e-6-float(bom[n]['H']))>.0001 or float(bom[n]['E'])!=1:err.append('BOM 数量或净重差异')
  if any(len(h['profile'])<2 for h in hs):err.append('单边圆环需复核截断或交孔')
  pins=[]
  if n in (names[0],names[3],names[-1]):
   pin=8 if n==names[-1] else 10
   cnt=2 if pin==8 else 4
   pins=[h for h in hs if diam(h)==pin and tip(h)==pin and h['axis']==2]
   if len(pins)!=cnt:err.append(f'Ø{pin} 定位孔 {len(pins)} / 要求 {cnt}')
   for h in pins:h['memo']=f'Ø{pin} H7 配铰待签，几何不证明公差'
   if n==names[0]:
    main=[h for h in hs if diam(h) in (10.2,10.25,10.5,12) and h['axis']==2]
    if len(main)!=12 or any(abs(length(h)-16)>.001 for h in main):err.append('12×M12 标称底孔或深度 16 不符')
    for h in main:h['memo']='M12 意图，实测底孔，牙深待签'
    if len(hs)>16:err.append('清单重点孔外另有 %d 个孔，规格待签'%(len(hs)-16))
   else:
    d,k=(9,8) if pin==8 else (13.5,12)
    main=[h for h in hs if diam(h)==d and tip(h)>d and h['axis']==2]
    if len(main)!=k:err.append(f'Ø{d} 沉头孔 {len(main)} / 要求 {k}')
    for h in main:
     y=h['profile'];a,b=max(zip(y,y[1:]),key=lambda ab:abs(ab[0][1]-ab[1][1]))
     ang=math.degrees(2*math.atan2(abs(b[1]-a[1]),2*abs(b[0]-a[0])))
     h['memo']=f'沉头 {num(ang)}°，口径 Ø{num(tip(h))}'
     if pin==10 and (abs(ang-90)>.01 or abs(tip(h)-27.2)>.001):err.append('法兰沉头口径或锥角与 Ø27.2 / 90° 不符')
    if len(hs)>k+cnt:err.append('另有 %d 个孔，未列入重点孔注释，规格待签'%(len(hs)-k-cnt))
  if n==names[3]:
   for h in hs:
    if tip(h)==24:h['memo']='Ø24 让位圆柱段，Z29.8–31.5，非独立通孔'
   err=[x.replace('法兰沉头口径或锥角与 Ø27.2 / 90° 不符','法兰沉头实测 Ø27.198 / 89.9916°，标称 Ø27.2 / 90°').replace('另有 2 个孔，未列入重点孔注释，规格待签','两处 Ø24 让位圆柱段及两处腰槽，待签') for x in err]
  if n in names[1:3]:
   err.append('实测靠肩凸出 3 mm，未见 1×1 清根槽，按工艺示意待签')
  if n in names[4:8] and hs:err.append('筋板附加孔待核')
  if n in names[1:3] and not any(h['axis']==1 for h in hs):err.append('未找到导轨侧完整圆孔')
  log[n]=dict(size=sz.tolist(),volume=volume,sw_volume=v,reference_volume=float(o['volume_mm3']),min=np.round(g['min_mm'],5).tolist(),max=np.round(g['max_mm'],5).tolist(),kernel=g['kernel'],holes=hs,warnings=list(dict.fromkeys(err)),arcs=len(arcs),pose=[a.tolist() for a in poses[n]])
 for d in [10,13.5]:
  a,b=[set(h['uv'] for h in log[n]['holes'] if diam(h) in ([10] if d==10 else inds)) for n,inds in [(names[0],[10.2,10.25,10.5,12]),(names[3],[13.5])]]
  if a!=b:
   for n in [names[0],names[3]]:log[n]['warnings'].append(f'法兰 Ø{d} 与底座不完全同轴')
 with (A/'P0_Feature_Check.csv').open('w',newline='',encoding='utf-8-sig') as f:
  w=csv.writer(f)
  w.writerow('图号,状态,XYZ包围盒mm,实测cm³,STEP_2记录cm³,差值mm³,数量,孔号,轴向,X,Y,Z,孔径或底孔mm,最大口径mm,孔深或总贯穿长mm,孔段边界(直径@轴坐标mm),沿轴两侧余厚mm,备注,差异或待核项'.split(','))
  for n,v in log.items():
   count=len(v['holes']);err='；'.join(v['warnings'])
   print(n,fmt(v['size']),round(v['volume']/1000,5),'cm³',count,'孔',('\033[91m警告 '+err+'\033[0m') if err else '对账通过')
   for h in v['holes'] or [None]:
    row=[n,'🔴 警告' if err else '实测',fmt(v['size']),v['volume']/1000,v['reference_volume']/1000,round(v['volume']-v['reference_volume'],6),1]
    if h:
     i=h['axis'];uv=list(h['uv']);uv.insert(i,'轴线')
     lo,hi=h['profile'][0][0],h['profile'][-1][0]
     row+=[h['id'],'XYZ'[i],*uv,diam(h),tip(h),round(length(h),5),holetext(h),fmt([lo-v['min'][i],v['max'][i]-hi]) if i==2 and n not in names[1:3] else '按局部截面',h.get('memo','仅几何，公差与螺纹待签')]
    else:row+=['']*10+['无完整圆孔']
    w.writerow(row+[err])
   if n==names[3]:
    for x in [-188,188]:
     for k,y1,y2,r,z1,z2 in [('长槽',129,135,10,29.8,31.5),('开口让位槽',0,135,26.3,31.5,36)]:
      for y in [y1,y2]:
       assert any(a==2 and abs(o[0]-x)<.001 and abs(o[1]-y)<.001 and abs(d-2*r)<.001 for a,o,d,angle in extract(edges_for(n)[0])[1])
      w.writerow([n,'🔴 警告',fmt(v['size']),v['volume']/1000,v['reference_volume']/1000,round(v['volume']-v['reference_volume'],6),1,k,'Z',x,str(y1)+' ~ '+str(y2),'轴线',r*2,r*2,round(z2-z1,4),f'Z{z1} ~ {z2}','局部台阶','圆弧端中心 Y 范围，非完整圆孔','槽形与清根要求待签'])
 (A/'features.json').write_text(json.dumps(log,ensure_ascii=False,indent=1),encoding='utf8')
if __name__=='__main__':review()
