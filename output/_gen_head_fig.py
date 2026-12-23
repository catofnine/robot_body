# -*- coding: utf-8 -*-
"""生成相机云台头四联图：A 轴测 / B 仰角 / C 回转 / D 换镜头"""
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
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" stroke-width="%s"%s/>'
             % (x, y, w, h, rx, fill, stroke, wid, d))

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
    R.append((s[:18], x0, y - fs * 0.8, w, fs))

CW, CH = 1620, 1180

# ── A 轴测 ──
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

tris = read_stl(os.path.join(OUT, 'camera_head_3dof.stl'))
xs = [t[i] for t in tris for i in (0, 3, 6)]
ys = [t[i] for t in tris for i in (1, 4, 7)]
CXm, CYm = (min(xs) + max(xs)) / 2.0, (min(ys) + max(ys)) / 2.0
AZ, AX = 40.0, -28.0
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
SA = min(580 / (max(pxs) - min(pxs)), 330 / (max(pys) - min(pys)))
AX0 = 390 - (min(pxs) + max(pxs)) / 2.0 * SA
AY0 = 390 + (min(pys) + max(pys)) / 2.0 * SA
rect(40, 110, 700, 500, '#fbfcfd', '#333', 1.8, rx=4)
txt(60, 146, 'A · 轴测总览（真实模型渲染）', 20, '#111', bold=True)
for _, pts, sh in polys:
    c = (168, 176, 188)
    col = '#%02x%02x%02x' % (int(c[0] * sh), int(c[1] * sh), int(c[2] * sh))
    A.append('<polygon points="' + ' '.join('%.1f,%.1f' % (AX0 + q[0] * SA, AY0 - q[1] * SA) for q in pts)
             + '" fill="' + col + '" stroke="' + col + '" stroke-width="0.3"/>')

# ── B 仰角 ──
rect(770, 110, 810, 500, '#fbfcfd', '#333', 1.8, rx=4)
txt(790, 146, 'B · 仰角：竖直为 0°，可调 30°~45°', 20, '#111', bold=True)
PX, PY, SP = 1180, 235, 1.0
def bp(ang, r):
    return (PX - r * math.sin(rad(ang)), PY + r * math.cos(rad(ang)))
rect(PX - 85, PY + 205, 170, 44, '#d7dde5', '#7a8494', 1.3)
rect(PX - 42, PY + 165, 84, 44, '#eef1f5', '#9aa3b2', 1.3)
for ang, col, dash, w in [(0, '#c9ced6', '5 5', 1.2), (30, '#8fb0d6', '7 5', 1.7),
                          (45, '#8fb0d6', '7 5', 1.7), (35, '#c8641a', None, 2.8)]:
    p1 = bp(ang, 30); p2 = bp(ang, 240)
    line(p1[0], p1[1], p2[0], p2[1], col, w, dash)

def band(a0, a1, ang, wt, fill, stroke):
    t1 = bp(ang, a0); t2 = bp(ang, a1)
    dx = math.cos(rad(ang)); dy = math.sin(rad(ang))
    poly([(t1[0] - dx * wt / 2, t1[1] - dy * wt / 2), (t1[0] + dx * wt / 2, t1[1] + dy * wt / 2),
          (t2[0] + dx * wt / 2, t2[1] + dy * wt / 2), (t2[0] - dx * wt / 2, t2[1] - dy * wt / 2)],
         fill, stroke, 1.6)
band(36, 142, 35, 84, '#d9e2ec', '#5b6675')      # 相机体
band(142, 238, 35, 42, '#f0d9b8', '#b8874a')     # 镜头
for ang, lab in [(0, '竖直 0°'), (30, '30°'), (35, '35° 工作'), (45, '45°')]:
    q = bp(ang, 268)
    txt(q[0], q[1], lab, 15, '#c8641a' if ang == 35 else '#667', anchor='middle')
arc = [bp(30 + k * 15.0 / 12, 210) for k in range(13)]
A.append('<polyline points="%s" fill="none" stroke="#c8641a" stroke-width="2.4"/>'
         % ' '.join('%.1f,%.1f' % p for p in arc))
txt(PX + 70, PY + 240, '可调 15°', 15, '#c8641a')

# ── C 回转 ──
rect(40, 640, 700, 470, '#fbfcfd', '#333', 1.8, rx=4)
txt(60, 676, 'C · 回转：俯视 360° 连续可停', 20, '#111', bold=True)
PX2, PY2, SC = 380, 895, 1.0
A.append('<circle cx="%.1f" cy="%.1f" r="%.1f" fill="none" stroke="#1d4f91" stroke-width="2" stroke-dasharray="9 6"/>'
         % (PX2, PY2, 200 * SC))
for az in (0, 120, 240):
    ex = PX2 + 200 * SC * math.cos(rad(az)); ey = PY2 - 200 * SC * math.sin(rad(az))
    line(PX2, PY2, ex, ey, '#1d4f91' if az == 0 else '#9cb6d6', 5 if az == 0 else 3,
         None if az == 0 else '7 5')
    rect(ex - 16, ey - 16, 32, 32, '#1d4f91' if az == 0 else '#eef2f7', '#1d4f91', 1.4)
rect(PX2 - 56, PY2 - 56, 112, 112, '#d7dde5', '#7a8494', 1.3)
txt(PX2, PY2 + 5, '回转座', 14, '#445', anchor='middle')
apc = [(PX2 + 245 * SC * math.cos(rad(k * 12)), PY2 - 245 * SC * math.sin(rad(k * 12))) for k in range(26)]
A.append('<polyline points="%s" fill="none" stroke="#1d4f91" stroke-width="2"/>'
         % ' '.join('%.1f,%.1f' % p for p in apc))
tip = apc[-1]; pre = apc[-3]
aa = math.atan2(tip[1] - pre[1], tip[0] - pre[0])
A.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#1d4f91"/>'
         % (tip[0], tip[1], tip[0] - 13 * math.cos(aa - 0.4), tip[1] - 13 * math.sin(aa - 0.4),
            tip[0] - 13 * math.cos(aa + 0.4), tip[1] - 13 * math.sin(aa + 0.4)))
txt(PX2 + 130, PY2 - 210, '360°', 20, '#1d4f91', bold=True)
txt(PX2, PY2 + 258, '实线＝当前位　虚线＝任意位', 15, '#667', anchor='middle')

# ── D 换镜头 ──
rect(770, 640, 810, 470, '#fbfcfd', '#333', 1.8, rx=4)
txt(790, 676, 'D · 换镜头：松卡扣 → 抽出 → 换入', 20, '#111', bold=True)
DXX, DYY = 900, 790
def coll(cx, cy, r1, r2, gap=32):
    a1 = [(cx + r2 * math.cos(rad(-90 + gap / 2 + k * (360 - gap) / 44)),
           cy + r2 * math.sin(rad(-90 + gap / 2 + k * (360 - gap) / 44))) for k in range(45)]
    a2 = [(cx + r1 * math.cos(rad(270 - gap / 2 - k * (360 - gap) / 44)),
           cy + r1 * math.sin(rad(270 - gap / 2 - k * (360 - gap) / 44))) for k in range(45)]
    A.append('<polygon points="%s" fill="#cfd6e0" stroke="#5b6675" stroke-width="1.7"/>'
             % ' '.join('%.1f,%.1f' % p for p in a1 + a2))
coll(DXX, DYY, 21, 30)
rect(DXX - 17, DYY - 54, 34, 22, '#c8641a', '#8a4510', 1.4)
txt(DXX, DYY + 74, '① 松卡扣', 15, '#c8641a', anchor='middle')
poly([(DXX + 90, DYY - 21), (DXX + 90, DYY + 21), (DXX + 165, DYY + 21), (DXX + 165, DYY - 21)],
     '#f0d9b8', '#b8874a', 1.6)
txt(DXX + 128, DYY + 48, '② 抽出 Φ40', 15, '#333', anchor='middle')
poly([(DXX + 250, DYY - 31), (DXX + 250, DYY + 31), (DXX + 345, DYY + 31), (DXX + 345, DYY - 31)],
     '#f0d9b8', '#b8874a', 1.6)
txt(DXX + 298, DYY + 60, '③ 换入 Φ60', 15, '#333', anchor='middle')
line(DXX + 38, DYY, DXX + 84, DYY, '#333', 1.6)
line(DXX + 172, DYY, DXX + 242, DYY, '#c8641a', 2.2)
A.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#c8641a"/>'
         % (DXX + 242, DYY, DXX + 229, DYY - 6, DXX + 229, DYY + 6))
txt(790, 940, '卡箍与镜头规格成对：Φ40 配内孔 Φ41 卡箍，Φ60 配大卡箍。', 15, '#445')
txt(790, 968, '换完必须复测标定；标定文件按“镜头＋卡箍”编号归档。', 15, '#445')
txt(790, 996, '锁紧后应无蠕动：漂移不超过 1 µm / 10 min。', 15, '#445')

A.insert(0, '<text x="40" y="52" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="30" fill="#111">'
            '相机云台头 —— 360° 回转 ／ 30~45° 仰角 ／ 镜头快速卡扣</text>')
A.insert(1, '<text x="40" y="86" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="18" fill="#666">'
            'A 整体结构　B 俯仰范围　C 回转范围　D 换镜头动作　｜　模型 camera_head_3dof.step　2026-10-18</text>')

bad = []
for i in range(len(R)):
    for j in range(i + 1, len(R)):
        a, b = R[i], R[j]
        if not (a[1] + a[3] < b[1] or b[1] + b[3] < a[1] or a[2] + a[4] < b[2] or b[2] + b[4] < a[2] + a[4]):
            bad.append((a[0], b[0]))
out = []
for nm, x0, y0, w0, s in R:
    if not (x0 >= 14 and x0 + w0 <= CW - 14 and y0 >= 14 and y0 + s <= CH - 14):
        out.append(nm)

svg = ('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" '
       'width="%d" height="%d" viewBox="0 0 %d %d">\n'
       '<rect width="100%%" height="100%%" fill="#ffffff"/>\n'
       '<rect x="14" y="14" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n'
       '%s\n</svg>\n') % (CW, CH, CW, CH, CW - 28, CH - 28, '\n'.join(A))
p = os.path.join(OUT, 'image_head_4panel.svg')
open(p, 'wb').write(svg.encode('utf-8'))
ET.parse(p)
b = open(p, 'rb').read()
print('texts=%d overlaps=%d outside=%d' % (len(R), len(bad), len(out)))
for x in bad[:8]:
    print('  overlap:', x)
for x in out[:8]:
    print('  outside:', x)
print('KB=%.1f XML=OK BOM=%s canvas=%dx%d' % (len(b) / 1024.0, b[:3] == b'\xef\xbb\xbf', CW, CH))
