# -*- coding: utf-8 -*-
"""D435i 云台头：A 轴测渲染 + B 背面基准剖视尺寸图"""
import struct, math, os, sys
import xml.etree.ElementTree as ET
try:
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception:
    pass

OUT = r'E:\research\robot_body\output'
def rad(d): return d * math.pi / 180.0
A = []; R = []
def rect(x, y, w, h, fill, stroke, wid=1.4, dash=None, rx=0):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" '
             'stroke-width="%s"%s/>' % (x, y, w, h, rx, fill, stroke, wid, d))
def line(x1, y1, x2, y2, col='#111', wid=1.4, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"%s/>'
             % (x1, y1, x2, y2, col, wid, d))
def poly(pts, fill, stroke, wid=1.4, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="%s"%s/>'
             % (' '.join('%.1f,%.1f' % p for p in pts), fill, stroke, wid, d))
def txt(x, y, s, fs=16, col='#111', anchor='start', bold=False):
    A.append('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Microsoft YaHei,SimHei,sans-serif" '
             'font-size="%d" fill="%s"%s>%s</text>'
             % (x, y, anchor, fs, col, ' font-weight="bold"' if bold else '', s))
    w = sum(fs * (1.0 if ord(c) > 0x2000 else 0.58) for c in s)
    x0 = x if anchor == 'start' else (x - w / 2 if anchor == 'middle' else x - w)
    R.append((s[:20], x0, y - fs * 0.8, w, fs))

CW, CH = 1560, 1000

# ══ A 轴测 ══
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
tris = read_stl(os.path.join(OUT, 'd435i_head.stl'))
xs = [t[i] for t in tris for i in (0, 3, 6)]
ys = [t[i] for t in tris for i in (1, 4, 7)]
CXm, CYm = (min(xs) + max(xs)) / 2.0, (min(ys) + max(ys)) / 2.0
AZ, AX = 38.0, -32.0
c1, s1 = math.cos(rad(AZ)), math.sin(rad(AZ))
c2, s2 = math.cos(rad(AX)), math.sin(rad(AX))
LX, LY, LZ = -0.35, 0.45, 0.82
polys = []; pxs = []; pys = []
for t in tris:
    pts = []
    for i in (0, 3, 6):
        x = t[i] - CXm; y = t[i + 1] - CYm; z = t[i + 2]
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
    polys.append(((pts[0][2] + pts[1][2] + pts[2][2]) / 3.0, pts, 0.30 + 0.70 * lam))
    for q in pts:
        pxs.append(q[0]); pys.append(q[1])
polys.sort(key=lambda q: q[0])
SA = min(480 / (max(pxs) - min(pxs)), 420 / (max(pys) - min(pys)))
AX0 = 330 - (min(pxs) + max(pxs)) / 2.0 * SA
AY0 = 500 + (min(pys) + max(pys)) / 2.0 * SA
rect(40, 110, 580, 540, '#fbfcfd', '#333', 1.8, rx=4)
txt(60, 146, 'A · 轴测（真实 D435i 模型）', 19, '#111', bold=True)
for _, pts, sh in polys:
    c = (166, 174, 186)
    col = '#%02x%02x%02x' % (int(c[0] * sh), int(c[1] * sh), int(c[2] * sh))
    A.append('<polygon points="' + ' '.join('%.1f,%.1f' % (AX0 + q[0] * SA, AY0 - q[1] * SA) for q in pts)
             + '" fill="' + col + '" stroke="' + col + '" stroke-width="0.3"/>')

# ══ B 背面基准剖视 ══
rect(640, 110, 880, 540, '#fbfcfd', '#333', 1.8, rx=4)
txt(660, 146, 'B · 以背面为基准的安装关系（侧视，单位 mm）', 19, '#111', bold=True)
OX, OY, S = 730, 570, 4.2       # 屏幕原点（相机背面下角）与比例 mm->px
def q(y, z): return (OX + y * S, OY - z * S)
# 相机 25x25
poly([q(0, 0), q(25, 0), q(25, 25), q(0, 25)], '#d9e2ec', '#5b6675', 1.8)
txt(*q(12.5, 35), 'D435i 本体 90×25×25', 14, '#334', anchor='middle')
line(*q(0, 0), *q(0, 25), '#c8641a', 3.2)          # 背面（基准面）
txt(*q(-2, -6), '背面＝基准面', 15, '#c8641a', anchor='end')
# 间隙 17.5
line(*q(25, 14), *q(42.5, 14), '#8a94a3', 1.2, '6 4')
txt(*q(33.5, 17), '17.5', 15, '#445', anchor='middle')
txt(*q(33.5, 20.5), '线缆间隙', 13, '#667', anchor='middle')
# 安装板 8 厚 60 高（带线缆槽）
poly([q(42.5, -5), q(50.5, -5), q(50.5, 55), q(42.5, 55)], '#cfd6e0', '#5b6675', 1.8)
poly([q(42.5, -5), q(50.5, -5), q(50.5, 17), q(42.5, 17)], '#ffffff', '#5b6675', 1.6)
txt(*q(46.5, -9), '过线槽 h22', 13, '#c8641a', anchor='middle')
txt(*q(54, 40), '安装板', 14, '#334')
txt(*q(54, 36), '60 × 8', 13, '#667')
# 支柱
poly([q(25, 30), q(42.5, 30), q(42.5, 50), q(25, 50)], '#b9c3d1', '#5b6675', 1.6)
txt(*q(33.7, 40), '支柱', 12, '#334', anchor='middle')
# 1/4-20 螺栓
poly([q(8, 1.6), q(42.5, 1.6), q(42.5, -1.6), q(8, -1.6)], '#c8641a', '#8a4510', 1.4)
txt(*q(20, -6), '1/4-20 拧入 4.5', 13, '#c8641a', anchor='middle')
# 线缆
A.append('<polyline points="%s" fill="none" stroke="#2e7d32" stroke-width="3"/>'
         % ' '.join('%.1f,%.1f' % q(20, 2 + k * 0.6) for k in range(1)))
A.append('<path d="M %.1f %.1f C %.1f %.1f, %.1f %.1f, %.1f %.1f" fill="none" stroke="#2e7d32" stroke-width="3"/>'
         % (q(20, 2)[0], q(20, 2)[1], q(34, 2)[0], q(34, 2)[1], q(46, 12)[0], q(46, 12)[1], q(60, 12)[0], q(60, 12)[1]))
txt(*q(62, 9), 'USB-C 线缆', 13, '#2e7d32')
# 尺寸线
def dim(y1, y2, z, label):
    x1, y1s = q(y1, z); x2, y2s = q(y2, z)
    line(x1, y1s, x2, y2s, '#111', 1.3)
    txt((x1 + x2) / 2, y1s - 8, label, 14, '#111', anchor='middle')
dim(0, 25, 25.8, '25')
dim(25, 42.5, 25.8, '17.5')
dim(42.5, 50.5, 25.8, '8')
# 结论清单
txt(660, 700, '按你的四条要求逐项落实：', 17, '#111', bold=True)
items = [
    '① 背面基准：安装板前表面（橙色线）即贴合基准，三台相机共用同一基准面 → 光轴一致性靠加工保证。',
    '② 线缆空间：背面与安装板留 17.5 mm，并在板下方开 22 mm 高过线槽，插头不受力。',
    '③ 螺纹啮合：1/4-20 拧入 4.5 mm（模型值），M3 按 3~5 mm 控制，避免顶到主板。',
    '④ 散热：支架只接触背面，相机上/下/两侧全开放，仅两根支柱与中央螺柱座接触。',
    '⑤ 正面窗口：三窗（IR投射器 Φ10 / RGB Φ14 / IR相机 Φ12，凹深 2 mm），位置与直径按实物核对。',
]
for i, s in enumerate(items):
    txt(660, 738 + i * 32, s, 16, '#222')
txt(660, 930, '待配作：2×M3 孔位（实物定位，模型未开孔）、M3 螺钉长度、1/4-20 螺栓实际长度。', 15, '#8a4510')

A.insert(0, '<text x="40" y="52" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="28" fill="#111">'
            'D435i 云台头 —— 背面基准安装 ＋ 17.5 mm 线缆间隙 ＋ 360° 回转 ＋ 30~45° 仰角</text>')
A.insert(1, '<text x="40" y="86" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="17" fill="#666">'
            'A 轴测　B 安装关系剖视　｜　模型 d435i_head.step　｜　2026-10-18</text>')

bad = []
for i in range(len(R)):
    for j in range(i + 1, len(R)):
        a, b = R[i], R[j]
        if not (a[1] + a[3] < b[1] or b[1] + b[3] < a[1] or a[2] + a[4] < b[2] or b[2] + b[4] < a[2] + a[4]):
            bad.append((a[0], b[0]))
out = [nm for nm, x0, y0, w0, s in R
       if not (x0 >= 14 and x0 + w0 <= CW - 14 and y0 >= 14 and y0 + s <= CH - 14)]

svg = ('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" '
       'width="%d" height="%d" viewBox="0 0 %d %d">\n'
       '<rect width="100%%" height="100%%" fill="#ffffff"/>\n'
       '<rect x="14" y="14" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n'
       '%s\n</svg>\n') % (CW, CH, CW, CH, CW - 28, CH - 28, '\n'.join(A))
p = os.path.join(OUT, 'image_d435i_head.svg')
open(p, 'wb').write(svg.encode('utf-8'))
ET.parse(p)
b = open(p, 'rb').read()
print('texts=%d overlaps=%d outside=%d' % (len(R), len(bad), len(out)))
for x in bad[:8]: print('  overlap:', x)
for x in out[:8]: print('  outside:', x)
print('KB=%.1f XML=OK BOM=%s' % (len(b) / 1024.0, b[:3] == b'\xef\xbb\xbf'))
