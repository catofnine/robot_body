# -*- coding: utf-8 -*-
"""修正 STL：分两步
   步骤1 逐面把"存储法向"对齐到"绕序法向"（解决渲染发黑）
   步骤2 若整体有向体积为负，则全局翻转（交换 v1/v2 并翻转存储法向）
"""
import struct, os, glob

PARTS = r'E:\research\robot_body\output\model_\parts'


def signed_volume(d, n):
    V = 0.0
    for i in range(n):
        o = i * 50
        v0 = struct.unpack_from('<3f', d, o + 12)
        v1 = struct.unpack_from('<3f', d, o + 24)
        v2 = struct.unpack_from('<3f', d, o + 36)
        cx = v1[1]*v2[2] - v1[2]*v2[1]
        cy = v1[2]*v2[0] - v1[0]*v2[2]
        cz = v1[0]*v2[1] - v1[1]*v2[0]
        V += (v0[0]*cx + v0[1]*cy + v0[2]*cz) / 6.0
    return V


def fix_one(path):
    size = os.path.getsize(path)
    with open(path, 'rb') as f:
        header = f.read(80)
        n = struct.unpack('<I', f.read(4))[0]
        if 84 + n*50 != size:
            return ('SKIP', 0, 0, 0.0, 0.0)
        data = bytearray(f.read(n*50))

    V_before = signed_volume(data, n)
    norm_fixed = 0
    degen = []

    # 步骤1：逐面法向对齐绕序
    for i in range(n):
        o = i*50
        nx, ny, nz = struct.unpack_from('<3f', data, o)
        v0 = struct.unpack_from('<3f', data, o + 12)
        v1 = struct.unpack_from('<3f', data, o + 24)
        v2 = struct.unpack_from('<3f', data, o + 36)
        ax, ay, az = v1[0]-v0[0], v1[1]-v0[1], v1[2]-v0[2]
        bx, by, bz = v2[0]-v0[0], v2[1]-v0[1], v2[2]-v0[2]
        ux = ay*bz - az*by; uy = az*bx - ax*bz; uz = ax*by - ay*bx
        L = (ux*ux+uy*uy+uz*uz) ** 0.5
        if L < 1e-9:
            degen.append(i)
            continue
        if (nx*ux + ny*uy + nz*uz) / L < 0:
            struct.pack_into('<3f', data, o, -nx, -ny, -nz)
            norm_fixed += 1

    # 步骤2：全局朝向
    V_mid = signed_volume(data, n)
    swapped = 0
    if V_mid < 0:
        for i in range(n):
            o = i*50
            nx, ny, nz = struct.unpack_from('<3f', data, o)
            v1 = struct.unpack_from('<3f', data, o + 24)
            v2 = struct.unpack_from('<3f', data, o + 36)
            struct.pack_into('<3f', data, o, -nx, -ny, -nz)
            struct.pack_into('<3f', data, o + 24, *v2)
            struct.pack_into('<3f', data, o + 36, *v1)
            swapped += 1

    V_after = signed_volume(data, n)
    if norm_fixed or swapped:
        with open(path, 'wb') as f:
            f.write(header)
            f.write(struct.pack('<I', n))
            f.write(bytes(data))
    return ('FIXED' if (norm_fixed or swapped) else 'OK', norm_fixed, swapped, V_before, V_after)


print('=' * 78)
print('%-30s %8s %8s %14s %14s' % ('文件', '法向修正', '全局翻转', '体积修正前', '体积修正后'))
print('=' * 78)
for p in sorted(glob.glob(os.path.join(PARTS, '*.stl'))):
    st, nf, sw, vb, va = fix_one(p)
    print('%-30s %8d %8d %14.0f %14.0f  %s'
          % (os.path.basename(p), nf, sw, vb, va, st))
