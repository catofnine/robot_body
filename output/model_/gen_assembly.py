# -*- coding: utf-8 -*-
"""整机装配预览：读取各零件 STL，按规划坐标变换后合并为单一 STL"""
import struct, math, os

PARTS = r'E:\research\robot_body\output\model_\parts'
OUTDIR = r'E:\research\robot_body\output\model_\assembly'

def rot_matrix(rx, ry, rz):
    rx, ry, rz = math.radians(rx), math.radians(ry), math.radians(rz)
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    return [
        [cz*cy, cz*sy*sx - sz*cx, cz*sy*cx + sz*sx],
        [sz*cy, sz*sy*sx + cz*cx, sz*sy*cx - cz*sx],
        [-sy,   cy*sx,            cy*cx],
    ]

ARM_LEN, SH_Z, SH_X = 1189.0, 947.0, 240.0

ASM = [
    ('model_01_chassis.stl',        (0,0,0),   (0,0,0),          '底座'),
    ('model_02_rotary_table.stl',   (0,0,0),   (0,0,0),          '回转台'),
    ('model_09_torso_shell.stl',    (0,0,0),   (0,0,0),          '躯干'),
    ('model_17_combined_head.stl',  (0,0,0),   (0,0,994),        '头部'),
    ('model_10_robot_arm.stl',      (0,-90,0), (-SH_X, 0, SH_Z), '左臂'),
    ('model_10_robot_arm.stl',      (0, 90,0), ( SH_X, 0, SH_Z), '右臂'),
    ('model_11_gripper_hand.stl',   (0,-90,0), (-SH_X-ARM_LEN, 0, SH_Z), '左手'),
    ('model_11_gripper_hand.stl',   (0, 90,0), ( SH_X+ARM_LEN, 0, SH_Z), '右手'),
]

def read_stl(path):
    size = os.path.getsize(path)
    with open(path, 'rb') as f:
        f.read(80)
        n = struct.unpack('<I', f.read(4))[0]
        if 84 + n*50 != size:
            return None
        d = f.read(n*50)
    return [tuple(struct.unpack_from('<9f', d, i*50+12)[j:j+3] for j in (0,3,6)) for i in range(n)]

out = []
rep = []
for fname, rot, tr, note in ASM:
    p = os.path.join(PARTS, fname)
    if not os.path.exists(p):
        print('  缺失:', fname); continue
    tris = read_stl(p)
    if not tris:
        print('  读取失败:', fname); continue
    R = rot_matrix(*rot)
    tt = []
    for t in tris:
        nt = []
        for v in t:
            nt.append(tuple(R[i][0]*v[0] + R[i][1]*v[1] + R[i][2]*v[2] + tr[i] for i in range(3)))
        tt.append(tuple(nt))
    out.extend(tt)
    xs = [v[0] for t in tt for v in t]; ys = [v[1] for t in tt for v in t]; zs = [v[2] for t in tt for v in t]
    rep.append((note, len(tt), min(xs), max(xs), min(ys), max(ys), min(zs), max(zs)))

out_path = os.path.join(OUTDIR, 'model_full_assembly.stl')
with open(out_path, 'wb') as f:
    f.write(b'model_ full assembly'.ljust(80, b' '))
    f.write(struct.pack('<I', len(out)))
    for t in out:
        ax = [t[1][i]-t[0][i] for i in range(3)]
        bx = [t[2][i]-t[0][i] for i in range(3)]
        nx = ax[1]*bx[2]-ax[2]*bx[1]; ny = ax[2]*bx[0]-ax[0]*bx[2]; nz = ax[0]*bx[1]-ax[1]*bx[0]
        L = math.sqrt(nx*nx+ny*ny+nz*nz) or 1.0
        f.write(struct.pack('<3f', nx/L, ny/L, nz/L))
        for v in t:
            f.write(struct.pack('<3f', *v))
        f.write(struct.pack('<H', 0))

print('%-8s %6s  %-22s %-22s %-22s' % ('说明','面数','X范围','Y范围','Z范围'))
for note, n, x0, x1, y0, y1, z0, z1 in rep:
    print('%-8s %6d  [%6.0f,%6.0f]        [%6.0f,%6.0f]        [%6.0f,%6.0f]' % (note, n, x0, x1, y0, y1, z0, z1))
ax = [v[0] for t in out for v in t]; ay = [v[1] for t in out for v in t]; az = [v[2] for t in out for v in t]
print('-')
print('总计 %d 面   包围盒 X %.0f~%.0f  Y %.0f~%.0f  Z %.0f~%.0f'
      % (len(out), min(ax), max(ax), min(ay), max(ay), min(az), max(az)))
print('总尺寸 %.0f x %.0f x %.0f mm   %.2f MB'
      % (max(ax)-min(ax), max(ay)-min(ay), max(az)-min(az), os.path.getsize(out_path)/1024/1024))
