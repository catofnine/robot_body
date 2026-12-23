# -*- coding: utf-8 -*-
"""model_ 整机装配布局图：立面 Z 链 + 平面轮廓 + 接口明细表"""
import os, sys
import xml.etree.ElementTree as ET
try: sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception: pass

OUT = r'E:\research\robot_body\output\model_\assembly'
A = []; R = []

def rect(x, y, w, h, fill, stroke, wid=1.4, rx=0, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" stroke-width="%s"%s/>'
             % (x, y, w, h, rx, fill, stroke, wid, d))

def line(x1, y1, x2, y2, col='#111', wid=1.2, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"%s/>'
             % (x1, y1, x2, y2, col, wid, d))

def txt(x, y, s, fs=13, col='#111', anchor='start', bold=False):
    A.append('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="%d" fill="%s"%s>%s</text>'
             % (x, y, anchor, fs, col, ' font-weight="bold"' if bold else '', s))
    w = sum(fs * (1.0 if ord(c) > 0x2000 else 0.58) for c in s)
    x0 = x if anchor == 'start' else (x - w/2 if anchor == 'middle' else x - w)
    R.append((s[:24], x0, y - fs*0.8, w, fs))

# 零件表：名称, X范围, Y范围, Z范围, 颜色, 备注
P = [
    ('01 底座',      (-450, 450),  (-350, 350), (0, 312),     '#7fa8c9', '双轮内嵌, 轮径 Φ240'),
    ('02 回转台',    (-200, 200),  (-200, 200), (312, 384),   '#a8c97f', 'Φ400 转盘, 绕 Z 转'),
    ('03 过渡板',    (-350, 350),  (-180, 180), (384, 404),   '#c9b87f', '700×360×20'),
    ('07 柱底法兰',  (-170, 170),  (-170, 170), (404, 420),   '#c98f7f', '340×340, 内孔 300'),
    ('04 立柱 S1',   (-150, 150),  (-150, 150), (404, 1104),  '#9f9f9f', '300×300×10'),
    ('05 立柱 S2',   (-138, 138),  (-138, 138), (404, 1044),  '#b5b5b5', '276×276×10, 单边间隙 2'),
    ('06 立柱 S3',   (-126, 126),  (-126, 126), (404, 984),   '#cbcbcb', '252×252×10, 单边间隙 2'),
    ('09 躯壳',      (-230, 230),  (-180, 180), (600, 1120),  '#b8c9d9', '壁厚 3, 底部 310 过孔'),
    ('08 柱顶连接件',(-140, 140),  (-140, 140), (968, 984),   '#d9c9a8', '280×280×16'),
    ('15 头部',      (-100, 100),  (-85, 85),   (984, 1244),  '#d9b8c9', '装于 S3 顶面, R38 圆角'),
]

CW, CH = 1700, 1180
A.append('<text x="40" y="46" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="26" fill="#111">'
         'model_ 整机装配布局（11 件自建零件 + xArm 7 双臂 + Wuji Hand 2 ×2）</text>')
A.append('<text x="40" y="76" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="15" fill="#666">'
         '单位 mm，绝对坐标，Z 轴向上　｜　零件 Z 范围与接口关系用于 SolidWorks 对齐　｜　2026-11-19</text>')

# ============ 立面图（Z-X 平面）============
PX, PY, PW, PH = 40, 100, 760, 940
rect(PX, PY, PW, PH, '#fbfcfd', '#333', 1.8, rx=4)
txt(PX+16, PY+30, 'A · 立面（X-Z 平面）—— Z 坐标链', 17, '#111', bold=True)

Z0, Z1 = 0, 1300            # 显示范围
SC = (PH - 130) / Z1        # mm -> px
CX = PX + PW/2

def zy(z):  return PY + PH - 40 - z * SC
def xx(x):  return CX + x * SC * 0.9

# 地面线
line(PX+20, zy(0), PX+PW-20, zy(0), '#333', 2.4)
for i in range(0, 13):
    z = i * 100
    line(PX+20, zy(z), PX+PW-20, zy(z), '#e4e8ec', 0.8)
    txt(PX+24, zy(z)+4, str(z), 10, '#889')

for name, (x0, x1), (y0, y1), (z0, z1), col, note in P:
    rect(xx(x0), zy(z1), (x1-x0)*SC*0.9, (z1-z0)*SC, col, '#334', 1.3, rx=1)
    # 标注（Z 起点相同的零件错开标签，避免重叠）
    OFF = {'07': -4, '04': -20, '05': -36, '06': -52}.get(name[:2], -4)
    txt(CX, zy(z0) + OFF, '%s  Z%d~%d' % (name, z0, z1), 11, '#222', anchor='middle')

# 立柱伸缩范围标注
line(xx(150)+14, zy(404), xx(150)+14, zy(1104), '#b03a2e', 1.4, '4,3')
txt(xx(150)+18, zy(760), 'S1 全高 700', 11, '#b03a2e')
line(xx(126)+30, zy(984), xx(126)+30, zy(404), '#2e6b3a', 1.4, '4,3')
txt(xx(126)+34, zy(600), 'S3 顶 984', 11, '#2e6b3a')

txt(PX+16, PY+PH-14, '总高（含头）1244 ｜ 立柱伸缩行程 0~600（S3 顶 984~1584）', 12, '#555')

# ============ 平面图（X-Y）============
QX, QY, QW, QH = 830, 100, 480, 470
rect(QX, QY, QW, QH, '#fbfcfd', '#333', 1.8, rx=4)
txt(QX+16, QY+30, 'B · 平面（X-Y）—— 轮廓叠加', 17, '#111', bold=True)
SC2 = min((QW-70)/900, (QH-110)/700)
CCX, CCY = QX+QW/2, QY+QH/2+20

def px2(x): return CCX + x * SC2
def py2(y): return CCY - y * SC2

for name, (x0, x1), (y0, y1), (z0, z1), col, note in P:
    rect(px2(x0), py2(y1), (x1-x0)*SC2, (y1-y0)*SC2, 'none', col, 1.5)
txt(QX+16, QY+QH-14, '轮子 X ±250，Y ±120；躯壳 460×360；底座 900×700', 11, '#555')

# ============ 接口表 ============
TX, TY, TW, TH = 1330, 100, 330, 470
rect(TX, TY, TW, TH, '#fbfcfd', '#333', 1.6, rx=4)
txt(TX+14, TY+28, 'C · 关键接口', 16, '#111', bold=True)
rows = [
    ('底座 ↔ 回转台', 'Z 312'),
    ('回转台 ↔ 过渡板', 'Z 384'),
    ('过渡板 ↔ 柱底法兰', 'Z 404'),
    ('法兰 ↔ 立柱 S1', 'Z 404'),
    ('S1 内腔 ↔ S2', '单边 2 mm'),
    ('S2 内腔 ↔ S3', '单边 2 mm'),
    ('S3 顶 ↔ 柱顶件', 'Z 984'),
    ('柱顶件 ↔ 头部', 'Z 984'),
    ('躯壳 ⊂ 立柱', '间隙 27 mm'),
    ('躯壳侧 ↔ xArm7', '待定'),
    ('xArm7 J7 ↔ Wuji手', '需转接件'),
]
for i, (a, b) in enumerate(rows):
    y = TY + 62 + i*30
    txt(TX+16, y, a, 12, '#222')
    txt(TX+TW-16, y, b, 12, '#8a4510', anchor='end')
    if i < len(rows)-1:
        line(TX+14, y+9, TX+TW-14, y+9, '#e4e8ec', 0.8)

# ============ 底部明细 ============
BX, BY = 40, 1060
rect(BX, BY, CW-80, 96, '#fbfcfd', '#333', 1.4, rx=4)
txt(BX+16, BY+28, 'D · 交付状态', 15, '#111', bold=True)
txt(BX+16, BY+54, '已交付：model_01 底座 / 02 回转台 / 03 过渡板 / 04~06 立柱三节 / 07 柱底法兰 / 08 柱顶连接件 / 09 躯壳 / 15 头部（STEP，均通过体积解析对账）',
    12, '#222')
txt(BX+16, BY+76, '外部导入：xArm 7 STEP（用户已下载）/ Wuji Hand 2 左右手 STEP（44.4 + 43.6 MB，已验证 AP214、32 零件）　｜　待办：躯干↔臂基座接口、Wuji↔xArm 转接法兰',
    12, '#8a4510')

bad = []
for i in range(len(R)):
    for j in range(i+1, len(R)):
        a, b = R[i], R[j]
        if not (a[1]+a[3] < b[1] or b[1]+b[3] < a[1] or a[2]+a[4] < b[2] or b[2]+b[4] < a[2]+a[4]):
            bad.append((a[0], b[0]))
outside = [nm for nm, x0, y0, w0, s in R if not (x0 >= 8 and x0+w0 <= CW-8 and y0 >= 8 and y0+s <= CH-8)]

svg = ('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n'
       '<rect width="100%%" height="100%%" fill="#fff"/>\n'
       '<rect x="12" y="12" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n%s\n</svg>\n'
       ) % (CW, CH, CW, CH, CW-24, CH-24, '\n'.join(A))
p = os.path.join(OUT, 'image_assembly_layout.svg')
open(p, 'wb').write(svg.encode('utf-8'))
ET.parse(p)
print('texts=%d overlaps=%d outside=%d  KB=%.1f XML=OK' % (len(R), len(bad), len(outside), os.path.getsize(p)/1024.0))
for x in bad[:8]: print('  overlap:', x)
for x in outside[:8]: print('  outside:', x)
