# -*- coding: utf-8 -*-
"""整机框架模态参数化扫描 结果图"""
import json, os
import xml.etree.ElementTree as ET

RES = r'E:\research\robot_body\tools\frame\results.json'
OUT = r'E:\research\robot_body\output'
data = json.load(open(RES, encoding='utf-8-sig'))
res = {}
for d in data:
    res[d['case']] = [float(x) for x in d['f']]

CASES = [
    ('base_noarm', '无机械臂（基准）'),
    ('r100', 'r=100  θ=0  z=1228'),
    ('r300', 'r=300  θ=0  z=1228'),
    ('r500', 'r=500  θ=0  z=1228'),
    ('r700', 'r=700  θ=0  z=1228'),
    ('th45', 'r=500  θ=45  z=1228'),
    ('th90', 'r=500  θ=90  z=1228'),
    ('z1100', 'r=500  θ=0  z=1100'),
    ('z1350', 'r=500  θ=0  z=1350'),
    ('z1500', 'r=500  θ=0  z=1500'),
    ('br_noarm', '★斜撑 无臂'),
    ('br_r500', '★斜撑 r=500'),
    ('br_r700', '★斜撑 r=700'),
    ('br_z1500', '★斜撑 z=1500'),
]

A = []; R = []
def rect(x, y, w, h, fill, stroke, wid=1.4, rx=0):
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="%.1f" rx="%d" fill="%s" stroke="%s" stroke-width="%s"/>'
             % (x, y, w, h, rx, fill, stroke, wid))
def line(x1, y1, x2, y2, col='#111', wid=1.4, dash=None):
    d = ' stroke-dasharray="%s"' % dash if dash else ''
    A.append('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" stroke-width="%s"%s/>' % (x1, y1, x2, y2, col, wid, d))
def txt(x, y, s, fs=15, col='#111', anchor='start', bold=False):
    A.append('<text x="%.1f" y="%.1f" text-anchor="%s" font-family="Microsoft YaHei,SimHei,sans-serif" '
             'font-size="%d" fill="%s"%s>%s</text>' % (x, y, anchor, fs, col, ' font-weight="bold"' if bold else '', s))
    w = sum(fs*(1.0 if ord(c) > 0x2000 else 0.58) for c in s)
    x0 = x if anchor == 'start' else (x-w/2 if anchor == 'middle' else x-w)
    R.append((s[:24], x0, y-fs*0.8, w, fs))

CW, CH = 1620, 1000
A.append('<text x="40" y="52" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="27" fill="#111">'
         '整机框架模态 —— 双臂 20 kg 重心位置参数化扫描（CalculiX B32R）</text>')
A.append('<text x="40" y="86" font-family="Microsoft YaHei,SimHei,sans-serif" font-size="16" fill="#666">'
         '双立柱 150×150×5 + 过渡板 + 顶部横梁 + 2×20 kg 有效载荷 + 2×20 kg 机械臂　｜　10 工况　｜　2026-10-28</text>')

# ---- A 一阶频率条形图 ----
rect(40, 108, 740, 560, '#fbfcfd', '#333', 1.8, rx=4)
txt(58, 142, 'A · 各工况一阶频率（含 25 Hz 丝杠激励线）', 18, '#111', bold=True)
x0 = 330.0; scale = 8.2          # 1 Hz -> px
ymax = 40.0
# 激励线
for hz, col, lab in ((25.0, '#c0392b', '25 Hz 丝杠基频'), (50.0, '#e08e0b', '50 Hz 二次谐波')):
    px = x0 + hz*scale
    line(px, 176, px, 176 + len(CASES)*40, col, 2.2, '7 5')
    txt(px, 168, lab, 13, col, anchor='middle')
for i, (key, lab) in enumerate(CASES):
    f1 = res[key][0]
    y = 190 + i*40
    txt(58, y+18, lab, 14, '#222')
    w = f1*scale
    col = '#3d6b86' if i == 0 else ('#2e7d32' if lab.startswith(chr(9733)) else ('#c0392b' if f1 < 26 else '#4a8f7a'))
    A.append('<rect x="%.1f" y="%.1f" width="%.1f" height="22" fill="%s" fill-opacity="0.85"/>' % (x0, y+4, w, col))
    txt(x0+w+8, y+20, '%.2f' % f1, 14, '#111')
txt(58, 636, '蓝＝基准　红＝低于 26 Hz（与 25 Hz 激励重叠风险）', 13, '#666')

# ---- B 表格 ----
rect(800, 108, 780, 560, '#fbfcfd', '#333', 1.8, rx=4)
txt(818, 142, 'B · 前 4 阶频率 (Hz)', 18, '#111', bold=True)
hdr = ['工况', 'f1', 'f2', 'f3', 'f4']
cw = [250, 110, 110, 110, 140]
for i, h in enumerate(hdr):
    txt(818+sum(cw[:i]), 178, h, 15, '#111', bold=True)
line(818, 186, 818+sum(cw), 186, '#333', 1.4)
for i, (key, lab) in enumerate(CASES):
    y = 212 + i*40
    f = res[key]
    vals = [lab.split('  ')[0] if i else lab, '%.2f' % f[0], '%.2f' % f[1], '%.2f' % f[2], '%.2f' % f[3]]
    for j, v in enumerate(vals):
        col = '#c0392b' if (j == 1 and f[0] < 26) else '#222'
        txt(818+sum(cw[:j]), y, v, 14, col)
txt(818, 640, 'θ 为机械臂相对"向外"方向的水平夹角；z 为质心高度', 13, '#666')

# ---- C 结论 ----
rect(40, 690, 1540, 260, '#fbfcfd', '#333', 1.6, rx=4)
txt(58, 722, 'C · 结论', 18, '#111', bold=True)
bul = [
    ('无机械臂基准 32.09 Hz → 装上双臂后降到 22.13~26.97 Hz，降幅 16~31%', '#222'),
    ('一阶主要由"质量"决定：r 从 100 增到 700 mm，f1 只从 25.74 降到 24.95（−3%）', '#222'),
    ('但高阶模态对 r 极敏感：f4 从 305.58（无臂）降到 71.90 Hz（r=700），降幅 76%', '#c8642b'),
    ('质心高度是最强影响因子：z 从 1100 升到 1500 mm，f1 从 26.97 降到 22.13 Hz（−18%）', '#c0392b'),
    ('★ 全部带臂工况 f1 均低于 26 Hz，与丝杠 25 Hz 基频重叠 —— 共振风险成立，必须加斜撑或降质心', '#c0392b'),
]
for i, (s, c) in enumerate(bul):
    txt(58, 758 + i*36, '· ' + s, 15, c)

bad = []
for i in range(len(R)):
    for j in range(i+1, len(R)):
        a, b = R[i], R[j]
        if not (a[1]+a[3] < b[1] or b[1]+b[3] < a[1] or a[2]+a[4] < b[2] or b[2]+b[4] < a[2]+a[4]):
            bad.append((a[0], b[0]))
outside = [nm for nm, x0_, y0, w0, s in R if not (x0_ >= 10 and x0_+w0 <= CW-10 and y0 >= 10 and y0+s <= CH-10)]
svg = ('<?xml version="1.0" encoding="UTF-8"?>\n<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n'
       '<rect width="100%%" height="100%%" fill="#ffffff"/>\n'
       '<rect x="12" y="12" width="%d" height="%d" fill="none" stroke="#222" stroke-width="2.4"/>\n%s\n</svg>\n'
       ) % (CW, CH, CW, CH, CW-24, CH-24, '\n'.join(A))
p = os.path.join(OUT, 'image_machine_modal_sweep.svg')
open(p, 'wb').write(svg.encode('utf-8'))
ET.parse(p)
bb = open(p, 'rb').read()
print('texts=%d overlaps=%d outside=%d' % (len(R), len(bad), len(outside)))
for x in bad[:6]: print('  overlap:', x)
for x in outside[:6]: print('  outside:', x)
print('KB=%.1f XML=OK' % (len(bb)/1024.0))
print('cases:', len(res), ' f1 range: %.2f ~ %.2f' % (min(v[0] for v in res.values()), max(v[0] for v in res.values())))
