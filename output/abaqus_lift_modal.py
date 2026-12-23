# -*- coding: utf-8 -*-
"""
=====================================================================
assembly_twin_column_lift.step  -->  前 6 阶模态频率
Abaqus 6.14 (内置 Python 2.7) 兼容
---------------------------------------------------------------------
用法（本机实测的启动器路径）：
    "E:\\SIMULIA\\Abaqus\\Commands\\abaqus.bat" cae noGUI="E:\\research\\robot_body\\output\\abaqus_lift_modal.py"

也可在 Abaqus/CAE 里：File -> Run Script

单位制：mm / N / MPa / t / s        （质量用吨！40 kg = 0.040 t）
材料：铝合金 E=70 GPa, nu=0.33, rho=2.70e-9 t/mm^3
      （模型里的导轨、丝杠等钢件也按铝算 —— 质量略偏小，频率略偏高，属已知简化）

几何约定（来自本 STEP）：Z 范围 78~1228，底面在 Z=78 的过渡板上表面以下，
脚本自动读取包围盒，不写死坐标。
=====================================================================
"""
from abaqus import *
from abaqusConstants import *
from caeModules import *
import os
import math
import odbAccess

# ------------------------- 用户参数 -------------------------
STEP_FILE = r'E:\research\robot_body\output\assembly_twin_column_lift.step'
WORKDIR   = r'E:\research\robot_body\output\abaqus_run'

MODEL     = 'LiftModal'
JOB       = 'LiftModal'

E_AL      = 70000.0        # MPa
NU_AL     = 0.33
RHO_AL    = 2.70e-9        # t/mm^3

MASS_TOP_KG = 40.0         # 顶部总质量（kg）
SEED_SIZE   = 12.0         # 全局网格尺寸 mm（细碎特征多，先粗后细）
NUM_EIGEN   = 6
CPU         = 4
I_ROT       = 50.0         # t*mm^2，给质量点一个很小的转动惯量，避免零惯量告警

# ------------------------- 准备工作 -------------------------
if not os.path.isdir(WORKDIR):
    os.makedirs(WORKDIR)
os.chdir(WORKDIR)

if not os.path.isfile(STEP_FILE):
    raise RuntimeError('STEP not found: ' + STEP_FILE)

Mdb()

# ------------------------- 建模型 -------------------------
mdb.Model(name=MODEL, modelType=STANDARD_EXPLICIT)
m = mdb.models[MODEL]

p = m.PartFromGeometryFile(name='Lift',
                           geometryFile=STEP_FILE,
                           combine=False,
                           dimensionality=THREE_D,
                           type=DEFORMABLE_BODY,
                           scale=1.0)
print('[1] imported part: cells=%d  faces=%d  edges=%d'
      % (len(p.cells), len(p.faces), len(p.edges)))

a = m.rootAssembly
a.DatumCsysByDefault(CARTESIAN)
inst = a.Instance(name='Lift-1', part=p, dependent=ON)

# 材料与截面
mat = m.Material(name='AL6061')
mat.Elastic(table=((E_AL, NU_AL),))
mat.Density(table=((RHO_AL,),))
m.HomogeneousSolidSection(name='SEC-AL', material='AL6061', thickness=None)
p.SectionAssignment(region=(p.cells,), sectionName='SEC-AL',
                    offset=0.0, offsetType=MIDDLE_SURFACE,
                    thicknessAssignment=FROM_SECTION)

# 网格（C3D10 二阶四面体）
p.seedPart(size=SEED_SIZE, deviationFactor=0.1, minSizeFactor=0.1)
p.setElementType(regions=(p.cells,),
                 elemTypes=(mesh.ElemType(elemCode=C3D10, elemLibrary=STANDARD),))
p.generateMesh()
a.regenerate()
print('[2] mesh: nodes=%d  elements=%d' % (len(p.nodes), len(p.elements)))

# ------------------------- 包围盒与边界 -------------------------
try:
    bb = inst.getBoundingBox()
except Exception:
    bb = a.getBoundingBox()
zmin = bb[0][2]
zmax = bb[1][2]
tol = max(0.5, 0.005 * (zmax - zmin))
print('[3] bbox Z: %.2f ~ %.2f  (tol=%.2f)' % (zmin, zmax, tol))

# 底部全固定
botFaces = inst.faces.getByBoundingBox(-1.0e6, -1.0e6, zmin - 1.0,
                                       1.0e6,  1.0e6, zmin + tol)
a.Set(faces=botFaces, name='BOTTOM')
m.EncastreBC(name='FIX-BOTTOM', createStepName='Initial', region=a.sets['BOTTOM'])
print('[4] fixed bottom faces: %d' % len(botFaces))

# 顶部质量点：每根柱顶一个 RP + 运动耦合 + 点质量
topFaces = inst.faces.getByBoundingBox(-1.0e6, -1.0e6, zmax - tol,
                                       1.0e6,  1.0e6, zmax + 1.0)
nTop = len(topFaces)
if nTop == 0:
    raise RuntimeError('no top face found near Z=%.2f' % zmax)
mp = MASS_TOP_KG / 1000.0 / float(nTop)     # kg -> t，平均分配
print('[5] top faces: %d  -> mass %.4f t each (total %.1f kg)'
      % (nTop, mp, MASS_TOP_KG))

for i in range(nTop):
    f = topFaces[i]
    pt = f.pointOn[0]
    rpF = a.ReferencePoint(point=pt)
    rp = a.referencePoints[rpF.id]
    sSet = 'RP-%d' % (i + 1)
    sSurf = 'TOPSURF-%d' % (i + 1)
    a.Set(referencePoints=(rp,), name=sSet)
    a.Surface(side1Faces=(f,), name=sSurf)
    m.Coupling(name='CPL-%d' % (i + 1),
               controlPoint=a.sets[sSet],
               surface=a.surfaces[sSurf],
               influenceRadius=WHOLE_SURFACE,
               couplingType=KINEMATIC,
               u1=ON, u2=ON, u3=ON, ur1=ON, ur2=ON, ur3=ON)
    m.PointMassInertia(name='PM-%d' % (i + 1),
                       region=a.sets[sSet],
                       mass=mp,
                       i11=I_ROT, i22=I_ROT, i33=I_ROT)

# ------------------------- 频率提取步 -------------------------
m.FrequencyStep(name='FREQ', previous='Initial',
                numEigen=NUM_EIGEN, eigensolver=LANCZOS)
print('[6] frequency step: first %d modes (Lanczos)' % NUM_EIGEN)

mdb.saveAs(pathName=os.path.join(WORKDIR, MODEL + '.cae'))

# ------------------------- 提交与提取 -------------------------
job = mdb.Job(name=JOB, model=MODEL,
              numCpus=CPU, numDomains=CPU, multiprocessingMode=DEFAULT)
job.submit(consistencyChecking=OFF)
job.waitForCompletion()
print('[7] job finished: %s' % job.status)

odbPath = os.path.join(WORKDIR, JOB + '.odb')
odb = odbAccess.openOdb(odbPath)
frames = odb.steps['FREQ'].frames

outLines = []
outLines.append('Mode |   Frequency (Hz)')
outLines.append('-----+-----------------')
for i in range(len(frames)):
    fq = frames[i].frequency
    outLines.append('%4d | %15.3f' % (i + 1, fq))
    print(outLines[-1])
odb.close()

txt = os.path.join(WORKDIR, 'modal_result.txt')
fh = open(txt, 'w')
fh.write('\n'.join(outLines) + '\n')
fh.write('\n--- setup ---\n')
fh.write('STEP        : %s\n' % STEP_FILE)
fh.write('Material    : AL E=%.1f MPa nu=%.2f rho=%.3e t/mm3\n' % (E_AL, NU_AL, RHO_AL))
fh.write('Mesh        : C3D10, global seed %.1f mm\n' % SEED_SIZE)
fh.write('Top mass    : %.1f kg over %d points (%.4f t each)\n'
         % (MASS_TOP_KG, nTop, mp))
fh.write('Boundary    : ENCASTRE at Z=%.2f\n' % zmin)
fh.close()
print('[8] result written to: %s' % txt)

# ------------------------- 参考与提醒 -------------------------
# * 手算参考：顶端集中 40 kg、两柱并联悬臂 -> 约 74.4 Hz。
#   本 FEA 还包含立柱、导轨、丝杠、防尘罩等自身质量（约 20~30 kg），
#   所以前几阶会比 74.4 Hz 低，这是预期结果，不是算错。
# * 若网格生成很慢或失败（模型含导轨、丝杠、螺纹等细碎特征）：
#   - 把 SEED_SIZE 放大到 20~25 mm 再试；
#   - 或在 CAE 里先用 Virtual Topology / Geometry Edit 去掉小圆角与螺纹；
#   - 或干脆用简化几何（两根方管 + 底法兰 + 过渡板）单独建一个对比模型。
# * 结果里前 6 阶应无 0 Hz（底面全固定，刚体模态已被约束）。
# * 若需 40 kg 只加在一根柱顶，把 MASS_TOP_KG 乘 2 并把 mp 只赋给 i==0。
