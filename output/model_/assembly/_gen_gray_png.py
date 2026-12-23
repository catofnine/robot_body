# -*- coding: utf-8 -*-
"""整机浅灰着色渲染 -> PNG（正交投影 + Lambert + 画家算法 + Pillow 光栅化）"""
import struct, math, os, sys
try: sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception: pass
from PIL import Image, ImageDraw, ImageFont

ASSEM = r'E:\research\robot_body\output\model_\assembly\model_full_assembly.stl'
OUTPNG = r'E:\research\robot_body\output\model_\assembly\model_full_assembly_gray.png'

W, H = 2200, 1150
AZ, AX = 16.0, -26.0
LIGHT = (-0.40, -0.36, 0.84)
BASE = (205, 208, 212)      # 浅灰基色（接近 SW 默认外观）
SHADOW = 0.22               # 暗面系数
HILIGHT = 1.06              # 亮面系数


def read_stl(p):
    size = os.path.getsize(p)
    with open(p, 'rb') as f:
        f.read(80); n = struct.unpack('<I', f.read(4))[0]
        if 84 + n*50 != size:
            return None
        d = f.read(n*50)
    return [tuple(struct.unpack_from('<9f', d, i*50+12)[j:j+3] for j in (0, 3, 6)) for i in range(n)]


tris = read_stl(ASSEM)
xs = [v[0] for t in tris for v in t]
ys = [v[1] for t in tris for v in t]
zs = [v[2] for t in tris for v in t]
CX, CY, CZ = (min(xs)+max(xs))/2, (min(ys)+max(ys))/2, (min(zs)+max(zs))/2
print('bbox X %.0f~%.0f  Y %.0f~%.0f  Z %.0f~%.0f' % (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))

c1, s1 = math.cos(math.radians(AZ)), math.sin(math.radians(AZ))
c2, s2 = math.cos(math.radians(AX)), math.sin(math.radians(AX))

proj = []
for t in tris:
    pts = []
    for v in t:
        x, y, z = v[0]-CX, v[1]-CY, v[2]-CZ
        x1 = x*c1 - y*s1
        y1 = x*s1 + y*c1
        sx = x1
        sy = y1*c2 - z*s2
        sz = y1*s2 + z*c2
        pts.append((sx, sy, sz))
    ux, uy, uz = pts[1][0]-pts[0][0], pts[1][1]-pts[0][1], pts[1][2]-pts[0][2]
    vx, vy, vz = pts[2][0]-pts[0][0], pts[2][1]-pts[0][1], pts[2][2]-pts[0][2]
    nx, ny, nz = uy*vz-uz*vy, uz*vx-ux*vz, ux*vy-uy*vx
    ln = math.sqrt(nx*nx+ny*ny+nz*nz)
    if ln == 0 or nz/ln < -0.02:
        continue
    lam = (nx*LIGHT[0] + ny*LIGHT[1] + nz*LIGHT[2]) / ln
    lam = max(0.0, min(1.0, lam))
    f = SHADOW + (HILIGHT - SHADOW) * lam
    col = (max(0, min(255, int(BASE[0]*f))),
           max(0, min(255, int(BASE[1]*f))),
           max(0, min(255, int(BASE[2]*f))))
    proj.append(((pts[0][2]+pts[1][2]+pts[2][2])/3.0, pts, col))
proj.sort(key=lambda q: q[0])
print('visible faces:', len(proj))

minx = min(q[0] for p in proj for q in p[1]); maxx = max(q[0] for p in proj for q in p[1])
miny = min(q[1] for p in proj for q in p[1]); maxy = max(q[1] for p in proj for q in p[1])
PAD = 90
sc = min((W-2*PAD)/(maxx-minx), (H-2*PAD-70)/(maxy-miny))
ox = W/2 - (minx+maxx)/2*sc
oy = H/2 + (miny+maxy)/2*sc + 20

img = Image.new('RGB', (W, H), (250, 251, 252))
dr = ImageDraw.Draw(img)
for _, pts, col in proj:
    xy = [(ox + q[0]*sc, oy - q[1]*sc) for q in pts]
    dr.polygon(xy, fill=col, outline=col)
# 边框
dr.rectangle([16, 16, W-16, H-16], outline=(200, 204, 210), width=2)

def font(sz):
    for f in (r'C:\Windows\Fonts\msyh.ttc', r'C:\Windows\Fonts\simhei.ttf', r'C:\Windows\Fonts\arial.ttf'):
        try:
            return ImageFont.truetype(f, sz)
        except Exception:
            pass
    return ImageFont.load_default()

dr.text((42, 34), 'model_ 整机装配总图', font=font(38), fill=(30, 32, 36))
dr.text((42, 86), '底座 + 回转台 + 立柱三节 + 躯干 + 头部 + 双臂 + 双手　｜　3448 × 700 × 1244 mm',
        font=font(22), fill=(110, 114, 120))
dr.text((42, H-52), '正交投影 / Lambert 浅灰着色　｜　单位 mm　｜　Z 轴向上　｜　2026-11-19',
        font=font(20), fill=(140, 144, 150))

img.save(OUTPNG, optimize=True)
print('out:', OUTPNG, '%.2f MB' % (os.path.getsize(OUTPNG)/1024/1024))
