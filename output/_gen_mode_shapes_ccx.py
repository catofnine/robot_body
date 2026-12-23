# -*- coding: utf-8 -*-
"""用 CalculiX .frd 的振型数据画图：A 一阶弯曲 / B 扭转 / C 轴向 / D 二阶弯曲 / E 频率表"""
import os, math, collections
import xml.etree.ElementTree as ET

FRD = r'E:\research\robot_body\tools\column_modal.frd'
OUT = r'E:\research\robot_body\output'
FREQ = [27.49, 27.49, 230.31, 316.39, 413.16, 413.16]      # from column_modal.dat
KIND = ['bending', 'bending', 'torsion', 'axial', 'bending2', 'bending2']

# ---------------- 解析 frd ----------------
lines = open(FRD, encoding='latin-1').read().splitlines()
nodes = {}
i = 0
while i < len(lines):
    if lines[i][:6].strip() == '2C':
        i += 1
        while i < len(lines) and lines[i].startswith(' -1'):
            l = lines[i]
            try: nodes[int(l[3:13])] = (float(l[13:25]), float(l[25:37]), float(l[37:49]))
            except Exception: pass
            i += 1
    else:
        i += 1
modes = []
i = 0
while i < len(lines):
    if lines[i].startswith(' -4') and 'DISP' in lines[i]:
        j = i + 1
        while j < len(lines) and lines[j].startswith(' -5'): j += 1
        d = {}
        while j < len(lines) and lines[j].startswith(' -1'):
            l = lines[j]
            try: d[int(l[3:13])] = (float(l[13:25]), float(l[25:37]), float(l[37:49]))
            except Exception: pass
            j += 1
        if d: modes.append(d)
        i = j
    else:
        i += 1
print('nodes=%d  modes=%d' % (len(nodes), len(modes)))
assert len(modes) >= 6, 'need 6 mode blocks'

def layers(d):
    byz = collections.defaultdict(list)
    for n, (x, y, z) in nodes.items():
        if n in d: byz[round(z, 2)].append((x, y, d[n]))
    zs = sorted(byz)
    out = []
    for z in zs:
        pts = byz[z]
        cx = sum(p[0] for p in pts)/len(pts); cy = sum(p[1] for p in pts)/len(pts)
        ux = sum(p[2][0] for p in pts)/len(pts)
        uy = sum(p[2][1] for p in pts)/len(pts)
        uz = sum(p[2][2] for p in pts)/len(pts)
        ang = []
        for (x, y, u) in pts:
            r = math.hypot(x-cx, y-cy)
            if r > 60.0:
                tx, ty = -(y-cy)/r, (x-cx)/r
                ang.append((u[0]*tx + u[1]*ty)/r)
        rot = sum(ang)/len(ang) if ang else 0.0
        out.append((z, ux, uy, uz, rot))
    return out

L = [layers(d) for d in modes[:6]]
for m in range(6):
    row = L[m]
    print('mode %d: zmax=%.0f  ux_top=%+.4f uy_top=%+.4f uz_top=%+.4f rot_top=%+.3e  -> %s'
          % (m+1, row[-1][0], row[-1][1], row[-1][2], row[-1][3], row[-1][4], KIND[m]))

# ---------------- 画图 ----------------
A = []; R = []
def rect(x, y, w, h, fill, stroke, wid=1.4, rx=0, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" stroke-width="%s"%s/>'
             % (x, y, w, h, rx, fill, stroke, wid, d))
def line(x1, y1, x2, y2, col='#111', wid=1.4, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"%s/>' % (x1, y1, x2, y2, col, wid, d))
def poly(pts, fill, stroke, wid=1.4, op=None):
    o = ' fill-opacity="%s"' % op if op else ''
    A.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s"%s/>'
             % (' '.join('%.1f,%.1f' % p for p in pts), fill, stroke, wid, o))
def path(d, stroke, wid=1.8, dash=None):
    ds = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<path d="%s" fill="none" stroke="%s" stroke-width="%s"%s/>' % (d, stroke, wid, ds))
def txt(x, y, s, fs=15, col='#111', anchor='start', bold=False):
    A.append('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Microsoft YaHei,SimHei,sans-serif" '
             'font-size="%d" fill="%s"%s>%s</text>' % (x, y, anchor, fs, col, ' font-weight="bold"' if bold else '', s))
    w = sum(fs*(1.0 if ord(c) > 0x2000 else 0.58) for c in s)
    x0 = x if anchor == 'start' else (x-w/2 if anchor == 'middle' else x-w)
    R.append((s[:22], x0, y-fs*0.8, w, fs))

CW, CH = 1620, 1010
A.append('<text x="40" y="52" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="28" fill="#111">'
         'CalculiX 三维实体有限元振型 —— 150×150×5 铝方管 L=1130，顶端 40 kg</text>')
A.append('<text x="40" y="86" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="17" fill="#666">'
         'C3D8I 六面体 7,340 单元 / 13,124 节点 / 底端 120 节点全固定　振型按顶端位移归一化，放大显示　｜　2026-10-28</text>')

PY0 = 700.0; PH = 520.0          # 柱底屏幕 y 与柱高像素

def panel(x, w, title, sub):
    rect(x, 108, w, 640, '#fbfcfd', '#333', 1.8, rx=4)
    txt(x+18, 142, title, 18, '#111', bold=True)
    txt(x+18, 166, sub, 14, '#666')

def draw_bend(x, w, row, ntop):
    cxx = x + w/2.0
    line(cxx, PY0, cxx, PY0-PH, '#c9ced6', 1.4, '6 5')
    pp = []; nn = []
    for (z, ux, uy, uz, rot) in row:
        sx = cxx + ux/abs(ntop)*95.0
        sy = PY0 - (z/row[-1][0])*PH
        pp.append((sx-13, sy)); nn.append((sx+13, sy))
    poly(pp+nn[::-1], '#cfe0ea', '#3d6b86', 1.8, op='0.9')
    poly([(pp[-1][0]-30, pp[-1][1]-52), (pp[-1][0]+30, pp[-1][1]-52),
          (nn[-1][0]+30, nn[-1][1]-4), (nn[-1][0]-30, nn[-1][1]-4)], '#f0d9b8', '#b8874a', 1.6)
    line(cxx-60, PY0, cxx+60, PY0, '#c8641a', 3)

draw_bend(40, 360, L[0], max(abs(r[1]) for r in L[0]))
panel(40, 360, 'A · 第 1 阶  一阶弯曲  27.49 Hz', 'X 向与 Y 向同频简并（第 2 阶）')
txt(58, 660, '顶端 40 kg 质量块主导，', 14, '#666')
txt(58, 684, '柱身基本为直线弯曲', 14, '#666')

# B 扭转
panel(420, 380, 'B · 第 3 阶  扭转  230.31 Hz', '截面绕竖轴逐层旋转')
cxx = 610.0
line(cxx, PY0, cxx, PY0-PH, '#c9ced6', 1.2, '5 5')
mx = max(abs(r[4]) for r in L[2]) or 1.0
for (z, ux, uy, uz, rot) in L[2]:
    sy = PY0 - (z/L[2][-1][0])*PH
    if int(round(z)) % 141 == 0 or z == L[2][-1][0]:
        th = math.radians(rot/mx*38.0)
        half = 42.0
        pts = []
        for (dx, dy) in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            pts.append((cxx + (dx*half)*math.cos(th) - (dy*half)*math.sin(th),
                        sy - ((dx*half)*math.sin(th) + (dy*half)*math.cos(th))))
        poly(pts, '#e6eef4', '#3d6b86', 1.6)
txt(438, 660, '质量块极转动惯量 Jp=150', 14, '#666')
txt(438, 684, 'kg·mm²，把扭转压到 230 Hz', 14, '#666')

# C 轴向
panel(820, 250, 'C · 第 4 阶  轴向', '316.39 Hz')
cxx = 945.0
mz = max(abs(r[3]) for r in L[3]) or 1.0
line(cxx, PY0, cxx, PY0-PH, '#c9ced6', 1.2, '5 5')
top = L[3][-1]
sy_top = PY0 - PH*(1.0 + top[3]/mz*0.10)
rect(cxx-15, sy_top, 30, PY0-sy_top, '#cfe0ea', '#3d6b86', 1.6)
rect(cxx-34, sy_top-50, 68, 48, '#f0d9b8', '#b8874a', 1.6)
line(cxx+52, sy_top-24, cxx+52, PY0-PH+60, '#2e7d32', 2.4)
A.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#2e7d32"/>'
         % (cxx+52, PY0-PH+52, cxx+46, PY0-PH+66, cxx+58, PY0-PH+66))
txt(838, 660, '整体上下伸缩，', 14, '#666')
txt(838, 684, '与梁模型 325 Hz 吻合 3%', 14, '#666')

# D 二阶弯曲
draw_bend(1090, 360, L[4], max(abs(r[1]) for r in L[4]))
panel(1090, 360, 'D · 第 5 阶  二阶弯曲  413.16 Hz', 'S 形，中间一个反弯点')
txt(1108, 660, '梁模型给 569 Hz，偏高 27%', 14, '#c8641a')
txt(1108, 684, '因为漏了质量块转动惯量', 14, '#c8641a')

# E 表
rect(40, 762, 800, 218, '#fbfcfd', '#333', 1.6, rx=4)
txt(58, 792, 'E · 前 6 阶（CalculiX 三维实体结果）', 17, '#111', bold=True)
hdr = ['阶', '频率 Hz', '振型', '说明']
cw = [50, 110, 130, 480]
for i, h in enumerate(hdr):
    txt(58+sum(cw[:i]), 828, h, 15, '#111', bold=True)
line(58, 836, 58+sum(cw), 836, '#333', 1.4)
notes = ['一阶弯曲（X/Y 简并）', '一阶弯曲（X/Y 简并）', '扭转（质量块 Jp 主导）',
         '轴向伸缩', '二阶弯曲', '二阶弯曲']
names = ['弯曲', '弯曲', '扭转', '轴向', '弯曲', '弯曲']
for i in range(6):
    y = 862 + i*19
    vals = [str(i+1), '%.2f' % FREQ[i], names[i], notes[i]]
    for j, v in enumerate(vals):
        txt(58+sum(cw[:j]), y, v, 14, '#222')

txt(870, 792, '关键结论', 17, '#111', bold=True)
for i, s in enumerate([
    '· 一阶 27.49 Hz（梁模型 29.83 / 解析 29.84）',
    '  三者夹逼，工程取值 28~29 Hz',
    '· 扭转 230 Hz，梁模型给 598 Hz 是错的',
    '  原因：梁模型把 40 kg 当无转动惯量质点',
    '· 前 6 阶顺序：弯曲(2)→扭转→轴向→弯曲(2)',
    '· 一阶与丝杠 25 Hz 基频仅差 3 Hz，须加斜撑']):
    txt(870, 820+i*24, s, 14, '#222')

bad = []
for i in range(len(R)):
    for j in range(i+1, len(R)):
        a, b = R[i], R[j]
        if not (a[1]+a[3] < b[1] or b[1]+b[3] < a[1] or a[2]+a[4] < b[2] or b[2]+b[4] < a[2]+a[4]):
            bad.append((a[0], b[0]))
outside = [nm for nm, x0, y0, w0, s in R if not (x0 >= 10 and x0+w0 <= CW-10 and y0 >= 10 and y0+s <= CH-10)]
svg = ('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n'
       '<rect width="100%%" height="100%%" fill="#ffffff"/>\n'
       '<rect x="12" y="12" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n%s\n</svg>\n'
       ) % (CW, CH, CW, CH, CW-24, CH-24, '\n'.join(A))
p = os.path.join(OUT, 'image_mode_shapes_ccx.svg')
open(p, 'wb').write(svg.encode('utf-8'))
ET.parse(p)
bb = open(p, 'rb').read()
print('texts=%d overlaps=%d outside=%d' % (len(R), len(bad), len(outside)))
for x in bad[:6]: print('  overlap:', x)
for x in outside[:6]: print('  outside:', x)
print('KB=%.1f XML=OK BOM=%s' % (len(bb)/1024.0, bb[:3] == b'\xef\xbb\xbf'))
