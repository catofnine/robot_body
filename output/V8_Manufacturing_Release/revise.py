from stage import *
backup=P('Audit/previous')
backup.mkdir(exist_ok=True)
for f in ['inventory.json','measure.json','V8_Manufacturing_BOM.xlsx','V8_外协发图说明.md','bom.py','stage.py']:
 if not (backup/f).exists():shutil.copyfile(f,backup/f)
for f in P('To_Gemini').glob('*'):
 if not (backup/('Gemini_'+f.name)).exists():shutil.copyfile(f,backup/('Gemini_'+f.name))
inv=json.loads((backup/'inventory.json').read_text())
for rec in inv:
 if rec[0]=='V8_06_Carrier':
  q=P(rec[3]);dest=P('STEP/C_CNC_Alu_POM')/q.name
  if q.exists() and not dest.exists():q.rename(dest)
  assert sha(dest)==sha(v/'STEP/V8_06_Carrier.step')
  rec[2:]=['C',str(dest)]
P('inventory.json').write_text(json.dumps(inv,indent=1))
m=json.loads((backup/'measure.json').read_text())
m['V8_06_Carrier']['file_path']=str(dest.resolve())
P('measure.json').write_text(json.dumps(m,indent=1))
s=(backup/'bom.py').read_text(encoding='utf-8-sig').split("print('待确认")[0]
s=s.replace("audit('after')","audit('Audit/post')").replace("load('after.json')","load('Audit/post.json')")
s=s.replace('询价复核稿','仅限框架询价，严禁下料').replace('黄色为待确认项，点击文件名打开模型。重量按本次指定材料估算。','仅供估重，黄色项须复核。').replace("if id=='12' else","if id in ('06','12') else ('6061-T651',2.70) if id=='28' else")
s=s.replace(" remark='原表"+s.split(" remark='原表")[1].splitlines()[0],""" remark='右筋底部悬空，停发复核' if 'SideR' in k else '核对剩余焊脚' if 'SideL' in k else '仅包络，待展开' if guard else ''
 if id=='02':mat='Q355B｜焊后 550–600℃ 炉内去应力退火'
 if id=='29':mat='6061-T6｜T6 供货'
 note.update({'02':'焊前基准面留 2–3 mm，焊后龙门精铣；B 对 A 垂直度 0.04，清根 1×1','06':'核心件，锁定 7075-T6；8×M8，2×Ø8 销孔','17':'包围盒掏空率约 90.9%，评估改 7075-T6 或拼焊降本，未批准换材','28':'预拉伸消除应力板材，对称粗精铣防变形；右轨含11档卡槽','31':'深腔内拐角 ≥ R5 降本，核对 BK15','32':'深腔内拐角 ≥ R5 降本，4×Ø9×15 张紧槽'})""")
s=s.replace('待出展开图及固定孔','暂缓下料，改 1.5 mm 钣金折弯，补展开图及固定孔').replace("'本色待签' if pom","'黑色阳极氧化' if id=='29' else '本色待签' if pom")
s=s.replace("md.append(f'| {g}","priority='P0' if g=='A' or id in ('01','27') else 'P1'\n md.append(f'| {priority} | {g}")
s=s.replace('for item in source:',"""p['A2']='【高危安全阻断】 ① 台达 RS1 无抱闸，须改选带抱闸型号。 ② Zimmer MKS2001A 须获官方动态防坠确认或升级型号。严禁下料。'
p['A2'].fill=PatternFill('solid',fgColor='AD1525')
source.sort(key=lambda x:0 if 'Servo' in x['CAD编号'] else 1 if 'Arrestor' in x['CAD编号'] else 2 if x['CAD编号'] in ('底座法兰','正背跨板') else 3)
for item in source:""").replace(" row(p,[len(p._cells) and p.max_row-2,cat",""" if code in ('底座法兰','正背跨板') and '10642' in model:state+='。底法兰或正面跨接板评估由 ISO 10642 沉头改为 DIN 912 圆柱头沉孔 10.9/12.9 级螺钉'
 row(p,[p.max_row-2,cat""").replace("'FFFFFF',h=72)","'FFFFFF',h=98)\n if p.max_row<=5 or (code in ('底座法兰','正背跨板') and '10642' in model):\n  for cell in p[p.max_row]:cell.fill=PatternFill('solid',fgColor='FFE8E6');cell.font=Font(name='微软雅黑',size=10,color='A11320',bold=True)")
s=s.replace('131 个 ~$ 临时锁文件不属于基线','~$ 临时锁文件不属于基线').replace('待补 / 暂缓','待补 / 暂缓')
P('bom.py').write_text(s,encoding='utf8')
P('stage.py').write_text((backup/'stage.py').read_text(encoding='utf-8-sig').replace("('12','28','29')","('06','12','28','29')"),encoding='utf8')
