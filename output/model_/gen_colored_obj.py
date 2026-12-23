# -*- coding: utf-8 -*-
"""把各零件 STL 合并为一个带 MTL 材质的 OBJ（解决全黑显示问题）"""
import struct, os, glob

PARTS = r'E:\research\robot_body\output\model_\parts'
OUTDIR = r'E:\research\robot_body\output\model_\assembly'

# 零件 -> (材质名, R, G, B)
MATS = {
    'model_01_chassis':          ('Base_DarkGray',   0.32, 0.34, 0.37),
    'model_02_rotary_table':     ('Rotary_Silver',   0.78, 0.80, 0.83),
    'model_03_transition_plate': ('Plate_MidGray',   0.58, 0.60, 0.63),
    'model_04_column_s1':        ('Col_S1_Alu',      0.72, 0.74, 0.77),
    'model_05_column_s2':        ('Col_S2_Alu',      0.66, 0.68, 0.71),
    'model_06_column_s3':        ('Col_S3_Alu',      0.60, 0.62, 0.65),
    'model_07_column_base_flange': ('Flange_Steel',  0.45, 0.46, 0.48),
    'model_08_column_top_cap':   ('Cap_Steel',       0.50, 0.51, 0.53),
    'model_09_torso_shell':      ('Torso_White',     0.90, 0.90, 0.88),
    'model_10_robot_arm':        ('Arm_LightGray',   0.75, 0.76, 0.78),
    'model_11_gripper_hand':     ('Hand_Black',      0.16, 0.16, 0.18),
    'model_15_head':             ('HeadA_White',     0.88, 0.88, 0.86),
    'model_16_camera_head':      ('HeadB_Dark',      0.20, 0.21, 0.23),
    'model_17_combined_head':    ('Head_G1_White',   0.91, 0.91, 0.89),
}

def read_stl(path):
    size = os.path.getsize(path)
    with open(path, 'rb') as f:
        f.read(80)
        n = struct.unpack('<I', f.read(4))[0]
        if 84 + n * 50 != size:
            return None
        d = f.read(n * 50)
    tris = []
    for i in range(n):
        o = i * 50
        v = struct.unpack_from('<9f', d, o + 12)
        tris.append((v[0:3], v[3:6], v[6:9]))
    return tris

obj_lines = ['# model_ assembly (colored)', 'mtllib model_whole_colored.mtl']
mtl_lines = ['# materials for model_ assembly']
vcount = 0
stats = []

for p in sorted(glob.glob(os.path.join(PARTS, '*.stl'))):
    base = os.path.splitext(os.path.basename(p))[0]
    if base not in MATS:
        continue
    mname, r, g, b = MATS[base]
    tris = read_stl(p)
    if not tris:
        print('  SKIP (bad stl):', base)
        continue
    mtl_lines.append('newmtl %s' % mname)
    mtl_lines.append('Kd %.4f %.4f %.4f' % (r, g, b))
    mtl_lines.append('Ka %.4f %.4f %.4f' % (r*0.3, g*0.3, b*0.3))
    mtl_lines.append('Ks 0.25 0.25 0.25')
    mtl_lines.append('Ns 40.0')
    mtl_lines.append('illum 2')
    mtl_lines.append('')
    obj_lines.append('o %s' % base)
    obj_lines.append('usemtl %s' % mname)
    for t in tris:
        for v in t:
            obj_lines.append('v %.4f %.4f %.4f' % v)
        obj_lines.append('f %d %d %d' % (vcount+1, vcount+2, vcount+3))
        vcount += 3
    stats.append((base, mname, len(tris)))

obj_path = os.path.join(OUTDIR, 'model_whole_colored.obj')
mtl_path = os.path.join(OUTDIR, 'model_whole_colored.mtl')
with open(obj_path, 'w', encoding='utf-8') as f:
    f.write('\n'.join(obj_lines) + '\n')
with open(mtl_path, 'w', encoding='utf-8') as f:
    f.write('\n'.join(mtl_lines) + '\n')

print('=== 已合成带颜色的 OBJ ===')
for base, m, n in stats:
    print('  %-32s %-18s %6d 面' % (base, m, n))
print('\n  OBJ: %.2f MB   MTL: %.1f KB   顶点数 %d'
      % (os.path.getsize(obj_path)/1024/1024, os.path.getsize(mtl_path)/1024, vcount))
