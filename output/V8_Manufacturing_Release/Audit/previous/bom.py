from stage import *
sys.path.insert(0,'_libs')
import openpyxl as xl
from openpyxl.styles import Font,Alignment,PatternFill
from openpyxl.utils import get_column_letter as L
from openpyxl.worksheet.page import PageMargins
from openpyxl.worksheet.hyperlink import Hyperlink
from zipfile import ZipFile
from xml.etree import ElementTree as ET
def load(f):return json.loads(P(f).read_text(encoding='utf8'))
inv=load('inventory.json')
d=load('measure.json')
source=rows(next(v.glob('*csv')))
audit('after')
assert load('before.json')==load('after.json')
w=xl.Workbook()
w.remove(w.active)
navy='15344C';teal='106E71';amber='9A4F0B'
def row(s,vals,bg='FFFFFF',fg=navy,h=42,bold=False):
 s.append(vals)
 r=s.max_row
 s.row_dimensions[r].height=h
 for c in s[r]:
  c.fill=PatternFill('solid',fgColor=bg)
  c.font=Font(name='微软雅黑',size=10,bold=bold,color=fg)
  c.alignment=Alignment(vertical='center',wrap_text=True,horizontal='center' if c.column<=2 else 'right' if c.data_type in ('n','f') else 'left')
 return r
def sheet(name,sub,cols,width):
 s=w.create_sheet(name)
 for i,x in enumerate(width):s.column_dimensions[L(i+1)].width=x
 for txt,bg in [('V8   /   '+name,navy),(sub,teal)]:
  t=row(s,[txt],bg,'FFFFFF',28,True)
  s.merge_cells(start_row=t,end_row=t,start_column=1,end_column=len(width))
  s.cell(t,1).alignment=Alignment(vertical='center',horizontal='left',indent=1)
 row(s,cols.split('|'),navy,'FFFFFF',34,True)
 s.freeze_panes='D4';s.sheet_view.showGridLines=False;s.sheet_view.zoomScale=75
 s.sheet_properties.pageSetUpPr.fitToPage=True;s.page_setup.orientation='landscape';s.page_setup.paperSize='8';s.page_setup.fitToWidth=1;s.page_setup.fitToHeight=0;s.print_title_rows='1:3'
 s.oddFooter.center.text='V8   /   询价复核稿     &P / &N'
 return s
a=sheet('自制件外协加工清单','询价复核稿   /   A 焊件 · B 钢件及护罩 · C 铝及 POM    |    黄色为待确认项，点击文件名打开模型。重量按本次指定材料估算。','工艺组|序号|零件代号|零件名称|单台数量|材质与热处理状态|包围盒毛坯参考 X×Y×Z (mm)|理论单重 (kg)|总重 (kg)|表面处理|核心公差与焊后精铣要求|对应 STEP 文件名|2D 工程图待补状态|净体积 (cm³)|密度 (g/cm³)',[9,8,36,23,10,30,27,13,13,18,43,49,17,15,13])
p=sheet('外购标准件清单','以制造版 V8 采购清单为底稿。相同目录件按型号归并，紧固件按安装位置拆分。候选型号须回签。','序号|类别|代号或安装位置|品名|型号规格|品牌或标准|单台数量|关键接口|采购备注',[8,14,43,22,30,22,10,46,47])
b=sheet('发图核对与自检记录','V1–V8  795 / 795   ·   SHA-256、修改时间、只读属性差异均为 0   |   制造版原存 AP214 按哈希复制，未从 SolidWorks 重新导出。','序号|工艺组|零件代号|AP214 与 OCCT 检查|体积 (cm³)|SHA-256|实体 / 闭壳|来源及待核项',[8,10,39,27,16,73,14,48])
names=dict(zip('01 02 06 12 13 15 17 25 26 27 28 29 31 32 35 36'.split(),'共享底座 主立柱焊件 移动承载板 xArm接口板 共用底法兰RevA 外围加强筋 螺母转接座 正面跨接板 背面基座板 光学桥板 屏幕滑槽 屏幕背架 根部承推支座 电机座 张紧挡块 上游动支座'.split()))
note={'01':'M12 有效深16，Ø10 H7 与法兰配铰','02':'160×160×10 方管，焊后精铣 B 面，垂直度0.04，清根1×1','06':'8×M8，2×Ø8 销孔，换钢后复核升降载荷','12':'5×M5 深12，PCD110，校核工具空间','13':'基准 A 平面度0.03，12×Ø13.5 沉头，4×Ø10 H7','15':'焊脚尺寸待定，复核根部避让及焊接接触','17':'核对法兰与注油空间','25':'12×Ø9 沉头，2×Ø8 H7','26':'16×Ø9 沉头，核对滑槽安装孔','27':'顶面对 A 平行度0.04，8×Ø9 沉头，2×Ø8 H7','28':'M6 沉头齐平，右轨含11档卡槽','29':'衬条滑动间隙0.15，复核锁销','31':'复核 BK15 同轴及带轮通道','32':'4×Ø9×15 腰孔，核对顶丝接触面','35':'M8 横孔，2×M6 固定，后悬6','36':'复核 BF15 游动及轴端间隙'}
summary=collections.defaultdict(lambda:[0,0,0.])
cache={};md=[];old=0
made=sorted((g,k,n,P(f)) for k,n,g,f in inv if g)
assert len(made)==len(d)
for i,(g,k,n,f) in enumerate(made,1):
 id=k[3:5];guard='Guard' in k;pom='POM' in k
 name='同步带护罩' if guard else '耐磨衬条' if pom else names[id]
 suf=k.split('_')[-1]
 name+=(' '+suf if suf in 'L R FrontL FrontR RearL RearR SideL SideR 380 820 L1 L2 R1 R2'.split() else '')
 mat,rho=('黑色 POM',1.41) if pom else ('7075-T6',2.81) if id=='12' else ('6061-T6',2.70) if g=='C' else ('Q355B 焊后去应力退火',7.85) if g=='A' else ('薄钢板（暂估）' if guard else '钢（牌号待定）' if id=='06' else 'Q355B',7.85)
 remark='原表 S355NH，变更待签' if id=='02' else '原表 7075-T6，变更待签' if id in ['06','29'] else '仅包络，板厚与固定待定' if guard else '侧筋左右不对称，复核' if 'Side' in k else ''
 tol='厚3，间隙0.15，沉头不得凸出' if pom else '待出展开图及固定孔' if guard else note[id]
 v3=d[k]['volume_mm3']/1000
 kg=v3*rho/1000
 old+=v3*(2.81 if id in ('06','29') else rho)*n/1000
 size=' × '.join(f'{x:.3f}'.rstrip('0').rstrip('.') for x in d[k]['size_mm'])
 raw=f.read_bytes()
 assert raw.count(b'MANIFOLD_SOLID_BREP')==raw.count(b'CLOSED_SHELL')==1 and b'OPEN_SHELL' not in raw and b'AUTOMOTIVE_DESIGN' in raw[:1500] and v3>0 and sha(f)==sha(v/'STEP'/(k+'.step'))
 bg='FFF0D5' if remark else ('E3F2F1' if g=='A' else 'EAF1F9' if g=='B' else 'EEF2E2') if i%2 else 'F7FAFC'
 r=i+3
 row(a,[g,i,k,name,n,mat+(' / '+remark if remark else ''),size,f'=N{r}*O{r}/1000',f'=E{r}*H{r}','本色待签' if pom else '阳极氧化待签' if g=='C' else '防锈及遮蔽待签',tol,f.name,'待补 / 暂缓' if remark else '待补',v3,rho],bg,h=54)
 a[f'L{r}'].hyperlink=f.as_posix()
 cache['H'+str(r)]=kg;cache['I'+str(r)]=kg*n
 for j in 'HIN':a[j+str(r)].number_format='#,##0.0000'
 row(b,[i,g,k,'AP214 · OCCT 有效',v3,sha(f),'1 / 1',remark or 'V8 原 STEP 哈希一致'],bg)
 b[f'E{r}'].number_format='#,##0.0000'
 z=summary[g];z[0]+=1;z[1]+=n;z[2]+=kg*n
 md.append(f'| {g} | {k} | {name} | {n} | {tol} | {remark or "待补"} |')
a.auto_filter.ref=f'A3:O{r}';b.auto_filter.ref=f'A3:H{r}'
total=sum(z[2] for z in summary.values());count=sum(z[1] for z in summary.values())
row(a,['合计',None,'自制件（含护罩估重）',None,f'=SUM(E4:E{r})',None,None,None,f'=SUM(I4:I{r})'],navy,'FFFFFF',32,True)
cache[f'E{r+1}']=count;cache[f'I{r+1}']=total;a[f'I{r+1}'].number_format='#,##0.0000'
for x in ['历史基线 795 项，前后与存档逐项一致。131 个 ~$ 临时锁文件不属于基线，未作改动。','来源为制造版 V8 的 Audit/SolidWorks_V8_native.txt、verification_V8.txt、采购 CSV 和 STEP。法兰按 RevA 计。','体积来自 robot_cad 的 OCCT B-rep 读取。单重 kg = 体积 cm³ × 密度 g/cm³ ÷ 1000。包围盒不含余量。']:
 t=row(b,[x],teal,'FFFFFF',28);b.merge_cells(start_row=t,end_row=t,start_column=1,end_column=8)
buy={k:n for k,n,g,f in inv if not g}
pn={'03':'直线导轨','07':'滑块','05':'滚珠丝杠','11':'螺母','14':'丝杠支承座','19':'750 W 伺服电机','20':'钳制器与垫板','21':'缓冲块','30':'控制屏','31':'面板锁销','33':'HTD 5M 同步带轮','34':'HTD 5M 同步带','38':'张紧顶丝','XI':'xArm 6'}
for item in source:
 code,model,brand,detail,num,state=item.values()
 ids=code.split(' / ')
 if code.startswith('V8_'):
  if ids[0] not in buy:continue
  num=sum(buy.pop(k) for k in ids)
  name=pn[code[3:5]];cat='装配件'
  if 'Lock_Pin' in code:state='外购或自制待定，Ø8 不锈钢候选'
  if 'Servo' in code:state='RS1 无抱闸，选型待签'
  if 'Arrestor' in code:state='静态夹持候选，动态防坠能力未确认'
 else:
  cat='补充采购';num=int(num);name='驱动器' if code=='电控' else brand
  if 'Ø10' in model:model='Ø10 内螺纹淬硬定位销（孔 H7）'
  if '紧固' in brand:state+='。10.9 / 12.9 级按头型及连接复核'
 row(p,[len(p._cells) and p.max_row-2,cat,code,name,model,brand,num,detail,state],'EBF3F8' if p.max_row%2 else 'FFFFFF',h=72)
assert not buy,buy
for loc,model,num,why in [('导轨','M5',80,'4×20'),('滑块','M5',32,'8×4'),('支座、带轮、护罩、屏幕及钳制器','安装附件','待核','原清单未覆盖全部连接')]:
 row(p,[len(p._cells) and p.max_row-2,'待回签',loc,'补充紧固件',model,'待定',num,why,'按接口推算，核对随件供应，防止重购'],'FFF0D5')
p.auto_filter.ref=f'A3:I{p.max_row}'
file='V8_Manufacturing_BOM.xlsx'
w.save(file)
with ZipFile(file) as z:files={k:z.read(k) for k in z.namelist()}
import re
s=files['xl/worksheets/sheet1.xml'].decode()
for key,val in cache.items():
 s,n=re.subn(f'(<c r="{key}"[^>]*><f>[^<]*</f><v>)</v>',lambda m:m[1]+str(val)+'</v>',s)
 assert n==1,key
files['xl/worksheets/sheet1.xml']=s.encode()
with ZipFile(file,'w',8) as z:
 for key,val in files.items():z.writestr(key,val)
c=xl.load_workbook(file,data_only=True)
assert len(c.sheetnames)==3 and all(abs(c.worksheets[0][k].value-t)<1e-7 for k,t in cache.items())
print(dict(summary),len(made),count,total,old)
print('待确认：02 方管、06 承载板、29 背架材料，15 侧筋不对称，35 护罩，31 锁销，紧固件、抱闸及钳制器。')
P('V8_外协发图说明.md').write_text(f"""# V8 双立柱外协询价与发图核对

**询价复核稿，待二维图及材料回签后再下料。** 每台 {count} 件自制件，共 {len(made)} 份 AP214，净重估算 {total:.3f} kg，包含两件护罩包络，不含焊材、余量和外购件。

|工艺组|文件数|单台件数|净重 kg|
|---|---:|---:|---:|
"""+'\n'.join(f'|{g}|{z[0]}|{z[1]}|{z[2]:.3f}|' for g,z in summary.items())+f"""

## 交付范围

原制造版 V8 的 SolidWorks 插入日志记录了 83 个实例，按完整文件代号归并为 62 种。底法兰按最终 RevA 一件计，V8_35 与 V8_36 有同号异件，须按全名使用。导轨基准条随立柱，11 档卡槽随右轨，不重复下料。

STEP 取自制造版原存 AP214，逐件与 V8 SHA256_V8.txt 核对。ColumnV8.bas 采用 STEP 导入零件。当前 MCP 只能对仿真副本执行装配导出，未从原生零件重新导出，未验证副本装配引用。禁止把 _staging、脚本或依赖目录发送给供应商。待发包内容仅包括 STEP、清单及本说明，采购页可按需移除。

## 工艺与待签事项

- 本次指定 A 组 Q355B 焊后去应力退火。原立柱方管为 S355NH 160×160×10，代料、焊接顺序、坡口、焊脚、热处理制度及加工余量均需回签。两根立柱共用底法兰，先确认组焊定位与左右侧筋差异。
- 去应力后龙门精铣。底面基准 A 平面度 0.03 mm，导轨基准 B 对 A 垂直度 0.04 mm，清根槽 1×1 mm，顶面对 A 平行度 0.04 mm。须在二维图标注检测范围、配铰孔、有效牙深及表面处理遮蔽要求。STEP 底孔不能代替螺纹标注。
- V8_06 以钢估重，牌号待定。V8_29 按 6061-T6。两者原表均为 7075-T6，沿用原材料时全机自制件约 {old:.3f} kg。变更后须复核移动质量、驱动与原仿真假设。表面处理均待确认。
- 侧筋左 60×10×140，右约 34.63×10×80.8 mm，勿直接镜像。护罩按钢件包络暂估，待补钣金展开、固定及端部防护。面板锁销暂列采购。防坠、抱闸和紧固件选型按采购页回签。
- 795 个历史文件 SHA-256、修改时间和只读属性前后差异均为 0。对比记录见 before.json 和 after.json。

## 待补二维图

另需双柱组焊总图、装配基准与检验图、销孔配铰图、护罩展开图及紧固件明细。下表全部待出图，尺寸单位 mm。

|组|完整代号|名称|数量|重点|状态或风险|
|---|---|---|---:|---|---|
"""+'\n'.join(md),encoding='utf8')

