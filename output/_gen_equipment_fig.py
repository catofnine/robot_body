# -*- coding: utf-8 -*-
"""设备布局示意：整机 + 10 个设备包络，编号标注 + 图例"""
import struct, math, os, sys
import xml.etree.ElementTree as ET
try:
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception:
    pass

OUT = r'E:\research\robot_body\output'
def rad(d): return d * math.pi / 180.0
A = []; R = []
def rect(x, y, w, h, fill, stroke, wid=1.4, rx=0, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" '
             'stroke-width="%s"%s/>' % (x, y, w, h, rx, fill, stroke, wid, d))
def txt(x, y, s, fs=15, col='#111', anchor='start', bold=False):
    A.append('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Microsoft YaHei,SimHei,sans-serif" '
             'font-size="%d" fill="%s"%s>%s</text>'
             % (x, y, anchor, fs, col, ' font-weight="bold"' if bold else '', s))
    w = sum(fs * (1.0 if ord(c) > 0x2000 else 0.58) for c in s)
    x0 = x if anchor == 'start' else (x - w / 2 if anchor == 'middle' else x - w)
    R.append((s[:22], x0, y - fs * 0.8, w, fs))

def read_stl(p):
    size = os.path.getsize(p)
    with open(p, 'rb') as f:
        f.seek(80); n = struct.unpack('<I', f.read(4))[0]
        if 84 + n * 50 == size:
            d = f.read(n * 50)
            return [struct.unpack_from('<9f', d, i * 50 + 12) for i in range(n)]
        f.seek(0); t = []; b = []
        for ln in f:
            s = ln.strip()
            if s.startswith(b'vertex'):
                q = s.split(); b.extend((float(q[1]), float(q[2]), float(q[3])))
                if len(b) == 9:
                    t.append(tuple(b)); b = []
        return t

mach = read_stl(os.path.join(OUT, 'mesh_variant90.stl'))
eq0 = read_stl(os.path.join(OUT, 'equipment_layout.stl'))
xs = [t[i] for t in mach for i in (0, 3, 6)]
CX = (min(xs) + max(xs)) / 2.0
eq = [(t[0] + CX, t[1], t[2], t[3] + CX, t[4], t[5], t[6] + CX, t[7], t[8]) for t in eq0]

CW, CH = 1680, 1080
AZ, AX = 215.0, -55.0          # 后侧 3/4 视角
c1, s1 = math.cos(rad(AZ)), math.sin(rad(AZ))
c2, s2 = math.cos(rad(AX)), math.sin(rad(AX))
LX, LY, LZ = -0.35, 0.45, 0.82
COL = {0: (150, 162, 180), 1: (108, 176, 168)}   # 0 整机 灰蓝 / 1 设备 青绿
anyx = [t[i] for t in mach + eq for i in (0, 3, 6)]
anyy = [t[i] for t in mach + eq for i in (1, 4, 7)]
CXa, CYa = (min(anyx) + max(anyx)) / 2.0, (min(anyy) + max(anyy)) / 2.0
polys = []; pxs = []; pys = []
for t, tint in [(t, 0) for t in mach] + [(t, 1) for t in eq]:
    pts = []
    for i in (0, 3, 6):
        x = t[i] - CXa; y = t[i + 1] - CYa; z = t[i + 2]
        x1 = x * c1 - y * s1; y1 = x * s1 + y * c1
        pts.append((x1, y1 * c2 - z * s2, y1 * s2 + z * c2))
    ux, uy, uz = pts[1][0] - pts[0][0], pts[1][1] - pts[0][1], pts[1][2] - pts[0][2]
    vx, vy, vz = pts[2][0] - pts[0][0], pts[2][1] - pts[0][1], pts[2][2] - pts[0][2]
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    l = math.sqrt(nx * nx + ny * ny + nz * nz)
    if l == 0 or nz / l < -0.05:
        continue
    cr = (pts[1][0] - pts[0][0]) * (pts[2][1] - pts[0][1]) - (pts[1][1] - pts[0][1]) * (pts[2][0] - pts[0][0])
    if abs(cr) / 2.0 < 0.5:
        continue
    lam = (nx * LX + ny * LY + nz * LZ) / l
    if lam < 0: lam = 0
    polys.append(((pts[0][2] + pts[1][2] + pts[2][2]) / 3.0, pts, 0.32 + 0.68 * lam, tint))
    for q in pts:
        pxs.append(q[0]); pys.append(q[1])
polys.sort(key=lambda q: q[0])
S = min(760 / (max(pxs) - min(pxs)), 620 / (max(pys) - min(pys)))
OX = 470 - (min(pxs) + max(pxs)) / 2.0 * S
OY = 130 + max(pys) * S
def PJ(x, y, z):
    x1 = (x - CXa) * c1 - (y - CYa) * s1
    y1 = (x - Cxa) * s1 + (y - Cya) * c1 if False else (x - CXa) * s1 + (y - CYa) * c1
    return (OX + x1 * S, OY - (y1 * c2 - z * s2) * S)
for _, pts, sh, tint in polys:
    c = COL[tint]
    col = '#%02x%02x%02x' % (int(c[0] * sh), int(c[1] * sh), int(c[2] * sh))
    A.append('<polygon points="' + ' '.join('%.1f,%.1f' % (OX + q[0] * S, OY - q[1] * S) for q in pts)
             + '" fill="' + col + '" stroke="' + col + '" stroke-width="0.3"/>')

# 编号标记（模型坐标系 -> 屏幕）
def mark(x, y, z, label):
    q = PJ(x + CX, y, z)
    ok = (30 < q[0] < CW - 30 and 110 < q[1] < CH - 30)
    R.append(('mark' + label, q[0], q[1], 1, 1))
    A.append('<circle cx="%.1f" cy="%.1f" r="13" fill="#1f6f66" stroke="#fff" stroke-width="1.8"/>'
             % (q[0], q[1]))
    A.append('<text x="%.1f" y="%.1f" text-anchor="middle" font-family="Microsoft YaHei,SimHei,sans-serif" '
             'font-size="14" fill="#fff">%s</text>' % (q[0], q[1] + 5, label))
    return ok

ITEMS = [
    ('1', 0, -260, 650, '控制柜 600×250×400'),
    ('2', -250, -200, 170, '伺服组件 左 100×250×100'),
    ('3', 250, -200, 170, '伺服组件 右 100×250×100'),
    ('4', 0, -255, 148, 'Jetson+板卡 200×150×100'),
    ('5', -435, 55, 248, '限位开关 ×2（随臂板运动）100³'),
    ('6', -355, 55, 1048, '撞块 ×4（立柱固定）60×100×100'),
    ('7', -250, -100, 700, '拖链槽 左 50×100×1000'),
    ('8', 250, -100, 700, '拖链槽 右 50×100×1000'),
]
outof = []
for lb, x, y, z, _ in ITEMS:
    if not mark(x, y, z, lb):
        outof.append(lb)

# 图例（右侧）
LX0, LY0 = 900, 150
rect(880, 120, 770, 340, '#fbfcfd', '#333', 1.6, rx=4)
txt(900, 152, '设备清单与包络（单位 mm）', 18, '#111', bold=True)
for i, (lb, x, y, z, name) in enumerate(ITEMS):
    yy = 186 + i * 24
    txt(900, yy, lb + '  ' + name, 15, '#222')
txt(900, 444, '视角：后侧 3/4（设备均在立柱后方）　青绿＝设备包络　灰蓝＝整机', 14, '#666')

# 说明区
notes = [
    ('· 内腔（两柱之间，350×105）只放得下伺服组件（转 90°）；柜体与 Jetson 挂在立柱后侧。', '#222'),
    ('· 旋转包络：柜角点 (300,−385) → R = 488 mm，超过过渡板 R350、底盘 R250、手臂接口 R365 → 现场回转间隙按 490 核。', '#8a4510'),
    ('· 间隙：柜体后表面 Y=−385 与拖链槽 −125 之间 10 mm；电机顶 220 与拖链底 225 之间 5 mm。', '#222'),
    ('· 限位开关改为随臂安装板运动（每柱 1 只，装在板外端 100 mm 悬臂上）；撞块 60×100×100 固定立柱外侧：下块 Z 198~298、上块 Z 998~1098。', '#222'),
    ('· 这样立柱外侧面完全让给托盘，不再与托盘干涉；代价是开关线缆需走臂板拖链。', '#1f6f66'),
]
for i, (s, c) in enumerate(notes):
    txt(40, 800 + i * 26, s, 15, c)

A.insert(0, '<text x="40" y="52" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="28" fill="#111">'
            '设备布局示意 —— 控制柜 / 伺服组件 / Jetson / 限位开关 / 拖链槽</text>')
A.insert(1, '<text x="40" y="86" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="17" fill="#666">'
            '模型 equipment_layout.step　｜　尺寸暂定，后续可改　｜　2026-10-18</text>')

bad = []
for i in range(len(R)):
    for j in range(i + 1, len(R)):
        a, b = R[i], R[j]
        if not (a[1] + a[3] < b[1] or b[1] + b[3] < a[1] or a[2] + a[4] < b[2] or b[2] + b[4] < a[2] + a[4]):
            bad.append((a[0], b[0]))
outside = [nm for nm, x0, y0, w0, s in R
           if not (x0 >= 12 and x0 + w0 <= CW - 12 and y0 >= 12 and y0 + s <= CH - 12)]
svg = ('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" '
       'width="%d" height="%d" viewBox="0 0 %d %d">\n'
       '<rect width="100%%" height="100%%" fill="#ffffff"/>\n'
       '<rect x="12" y="12" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n'
       '%s\n</svg>\n') % (CW, CH, CW, CH, CW - 24, CH - 24, '\n'.join(A))
p = os.path.join(OUT, 'image_equipment_layout.svg')
open(p, 'wb').write(svg.encode('utf-8'))
ET.parse(p)
b = open(p, 'rb').read()
print('texts=%d overlaps=%d outside=%d markers_out=%s' % (len(R), len(bad), len(outside), outof))
for x in bad[:8]: print('  overlap:', x)
for x in outside[:8]: print('  outside:', x)
print('KB=%.1f XML=OK BOM=%s S=%.2f' % (len(b) / 1024.0, b[:3] == b'\xef\xbb\xbf', S))
