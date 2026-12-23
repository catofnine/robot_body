# -*- coding: utf-8 -*-
"""光影异常审计：有向体积 / 法向一致性 / 退化面 / 开放边
   不生成任何彩色文件，只输出诊断结论"""
import struct, os, glob

PARTS = r'E:\research\robot_body\output\model_\parts'


def audit(path):
    size = os.path.getsize(path)
    with open(path, 'rb') as f:
        f.read(80)
        n = struct.unpack('<I', f.read(4))[0]
        if 84 + n * 50 != size:
            return None
        d = f.read(n * 50)

    V = 0.0
    same = diff = degen = 0
    edges = {}
    for i in range(n):
        o = i * 50
        nx, ny, nz = struct.unpack_from('<3f', d, o)
        v0 = struct.unpack_from('<3f', d, o + 12)
        v1 = struct.unpack_from('<3f', d, o + 24)
        v2 = struct.unpack_from('<3f', d, o + 36)
        # 有向体积
        cx = v1[1]*v2[2] - v1[2]*v2[1]
        cy = v1[2]*v2[0] - v1[0]*v2[2]
        cz = v1[0]*v2[1] - v1[1]*v2[0]
        V += (v0[0]*cx + v0[1]*cy + v0[2]*cz) / 6.0
        # 绕序法向
        ax, ay, az = v1[0]-v0[0], v1[1]-v0[1], v1[2]-v0[2]
        bx, by, bz = v2[0]-v0[0], v2[1]-v0[1], v2[2]-v0[2]
        ux = ay*bz - az*by; uy = az*bx - ax*bz; uz = ax*by - ay*bx
        L = (ux*ux+uy*uy+uz*uz) ** 0.5
        if L < 1e-9:
            degen += 1
            continue
        if (nx*ux + ny*uy + nz*uz) / L >= 0:
            same += 1
        else:
            diff += 1
        # 边邻接统计（量化到 0.01mm 容差）
        pts = []
        for v in (v0, v1, v2):
            pts.append((round(v[0], 2), round(v[1], 2), round(v[2], 2)))
        for a, b in ((0, 1), (1, 2), (2, 0)):
            key = tuple(sorted((pts[a], pts[b])))
            if pts[a] == pts[b]:
                continue
            edges[key] = edges.get(key, 0) + 1

    open_e = sum(1 for c in edges.values() if c != 2)
    return dict(n=n, V=V, same=same, diff=diff, degen=degen, open_edges=open_e)


print('=' * 84)
print('%-30s %14s %6s %6s %6s %7s' % ('文件', '有向体积', '法向同', '法向反', '退化', '开放边'))
print('=' * 84)
bad_files = []
for p in sorted(glob.glob(os.path.join(PARTS, '*.stl'))):
    r = audit(p)
    name = os.path.basename(p)
    if r is None:
        print('%-30s  非二进制 STL / 尺寸异常' % name)
        continue
    issues = []
    if r['V'] <= 0:
        issues.append('法向朝内')
    if r['diff'] > 0:
        issues.append('%d面存储法向与绕序不符' % r['diff'])
    if r['open_edges'] > 0:
        issues.append('%d条开放边' % r['open_edges'])
    print('%-30s %14.1f %6d %6d %6d %7d  %s'
          % (name, r['V'], r['same'], r['diff'], r['degen'], r['open_edges'],
             ('★ ' + ', '.join(issues)) if issues else 'OK'))
    if issues:
        bad_files.append((name, issues))

print('=' * 84)
print('退化面（零面积三角形）说明：它们不构成可见表面，渲染时可能显示为黑点；')
print('开放边说明：邻接面数≠2，说明网格有破洞，背面会露出（发黑）。')
print()
if not bad_files:
    print('结论：全部 STL 光影正常 —— 法向朝外、无反向面、无破洞')
else:
    print('结论：以下文件存在问题：')
    for name, iss in bad_files:
        print('  - %s : %s' % (name, '; '.join(iss)))
