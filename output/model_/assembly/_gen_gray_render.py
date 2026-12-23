# -*- coding: utf-8 -*-
"""灰阶着色渲染：STL -> SVG（正交投影 + Lambert 灰阶 + 画家算法）"""
import struct, math, os, sys
import xml.etree.ElementTree as ET
try: sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception: pass

OUT = r'E:\research\robot_body\output\model_\assembly'
STL = r'E:\research\robot_body\output\model_\parts\model_09_torso_shell.stl'
TITLE = 'model_09 人形躯干 · 灰阶着色'
SUB = '正交投影　｜　Lambert 灰阶　｜　单位 mm'

def read_stl(p):
    size = os.path.getsize(p)
    with open(p, 'rb') as f:
        f.read(80); n = struct.unpack('<I', f.read(4))[0]
        if 84 + n*50 != size: return None
        d = f.read(n*50)
    tris = []
    for i in range(n):
        v = struct.unpack_from('<9f', d, i*50 + 12)
        tris.append((v[0:3], v[3:6], v[6:9]))
    return tris

tris = read_stl(STL)
if not tris:
    raise SystemExit('bad stl')
xs = [v[0] for t in tris for v in t]
ys = [v[1] for t in tris for v in t]
zs = [v[2] for t in tris for v in t]
CX, CY, CZ = (min(xs)+max(xs))/2, (min(ys)+max(ys))/2, (min(zs)+max(zs))/2
print('bbox X %.1f~%.1f Y %.1f~%.1f Z %.1f~%.1f' % (min(xs),max(xs),min(ys),max(ys),min(zs),max(zs)))

AZ, AX = 35.0, -22.0
L = (-0.42, -0.38, 0.82)      # 光从左上前方来
c1, s1 = math.cos(math.radians(AZ)), math.sin(math.radians(AZ))
c2, s2 = math.cos(math.radians(AX)), math.sin(math.radians(AX))

CW, CH = 1100, 900
MARGIN = 80
SCALE = min((CW-2*MARGIN)/max(max(xs)-min(xs), max(ys)-min(ys)),
            (CH-2*MARGIN-60)/max(max(zs)-min(zs), 1))

polys = []
for t in tris:
    pts = []
    for v in t:
        x, y, z = v[0]-CX, v[1]-CY, v[2]-CZ
        x1 = x*c1 - y*s1
        y1 = x*s1 + y*c1
        d1 = y1*c2 - z*s2
        d2 = y1*s2 + z*c2
        pts.append((x1, d1, d2))
    ux, uy, uz = pts[1][0]-pts[0][0], pts[1][1]-pts[0][1], pts[1][2]-pts[0][2]
    vx, vy, vz = pts[2][0]-pts[0][0], pts[2][1]-pts[0][1], pts[2][2]-pts[0][2]
    nx, ny, nz = uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx
    ln = math.sqrt(nx*nx+ny*ny+nz*nz)
    if ln == 0 or nz/ln < -0.05:      # 背面剔除
        continue
    lam = (nx*L[0] + ny*L[1] + nz*L[2]) / ln
    lam = max(0.0, min(1.0, lam))
    shade = 0.30 + 0.70 * lam          # 灰阶
    g = int(40 + 200*shade)            # 40~240 之间
    polys.append(((pts[0][2]+pts[1][2]+pts[2][2])/3.0, pts, g))
polys.sort(key=lambda q: q[0])

OX, OY = CW/2, CH/2 + 30
parts = ['<?xml version="1.0" encoding="UTF-8"?>',
         '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">' % (CW, CH, CW, CH),
         '<rect width="100%" height="100%" fill="#f7f8fa"/>',
         '<rect x="16" y="16" width="%d" height="%d" fill="none" stroke="#c8ccd2" stroke-width="1.5"/>' % (CW-32, CH-32),
         '<text x="40" y="52" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="24" fill="#222">%s</text>' % TITLE,
         '<text x="40" y="78" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="14" fill="#777">%s</text>' % SUB]
for _, pts, g in polys:
    col = '#%02x%02x%02x' % (g, g, g)
    pts_s = ' '.join('%.1f,%.1f' % (OX + q[0]*SCALE, OY - q[1]*SCALE) for q in pts)
    parts.append('<polygon points="%s" fill="%s" stroke="%s" stroke-width="0.25"/>' % (pts_s, col, col))
parts.append('</svg>')
p = os.path.join(OUT, 'image_torso_gray.svg')
open(p, 'wb').write('\n'.join(parts).encode('utf-8'))
ET.parse(p)
print('faces=%d visible=%d  KB=%.1f' % (len(tris), len(polys), os.path.getsize(p)/1024.0))
print('out:', p)
