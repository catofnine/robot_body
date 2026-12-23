# -*- coding: utf-8 -*-
"""model_ 阶段0 v2：遍历特征找基准面 -> 草图 -> 拉伸 -> 保存/导出
   SolidWorks 内部单位米，一律 /1000
"""
import os, sys, time, traceback
OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts'); EXPORT = os.path.join(OUT, 'export')
os.makedirs(PARTS, exist_ok=True); os.makedirs(EXPORT, exist_ok=True)
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'

def sel_plane_by_feature(model, want_index=0):
    """遍历特征，返回第 want_index 个 RefPlane 的名字"""
    planes = []
    f = model.FirstFeature()
    while f:
        try:
            if f.GetTypeName2() == 'RefPlane':
                planes.append(f.Name)
        except Exception:
            pass
        f = f.GetNextFeature()
    print('    planes found:', planes)
    return planes[want_index] if len(planes) > want_index else None

def main():
    import win32com.client as w
    t0 = time.time()
    # 早期绑定：生成 SolidWorks 类型库包装，否则 FirstFeature 等方法不可用
    from win32com.client import gencache
    sw = gencache.EnsureDispatch("SldWorks.Application")
    sw.Visible = True
    print('[1] COM %.1fs rev=%s' % (time.time()-t0, sw.RevisionNumber))
    if not os.path.exists(TPL):
        raise RuntimeError('template missing: ' + TPL)
    model = sw.NewDocument(TPL, 0, 0, 0)
    if model is None:
        raise RuntimeError('NewDocument failed')
    print('[2] part created')

    nm = sel_plane_by_feature(model, 0)
    if not nm:
        raise RuntimeError('no RefPlane')
    print('[3] using plane:', nm)

    # 选择基准面（多种方式尝试）
    ok = False
    try:
        ok = model.Extension.SelectByID2(nm, 'PLANE', 0, 0, 0, False, 0, None, 0)
        print('[4a] SelectByID2 ->', ok)
    except Exception as e:
        print('[4a] SelectByID2 failed:', e)
    if not ok:
        try:
            ok = model.SelectByID(nm, 'PLANE', 0, 0, 0)
            print('[4b] SelectByID ->', ok)
        except Exception as e:
            print('[4b] SelectByID failed:', e)
    if not ok:
        raise RuntimeError('cannot select plane')

    model.SketchManager.InsertSketch(True)
    sk = model.SketchManager
    hw, hh = 0.450, 0.350          # 900 x 700 的一半（米）
    sk.CreateLine(-hw, -hh, 0,  hw, -hh, 0)
    sk.CreateLine( hw, -hh, 0,  hw,  hh, 0)
    sk.CreateLine( hw,  hh, 0, -hw,  hh, 0)
    sk.CreateLine(-hw,  hh, 0, -hw, -hh, 0)
    sk.InsertSketch(True)
    print('[5] sketch done')

    fm = model.FeatureManager
    fm.FeatureExtrusion3(True, False, False, 0, 0, 0.180, 0.0,
                         False, False, False, False, 0.0, 0.0,
                         False, False, False, False,
                         True, True, True, 0, 0.0, False)
    print('[6] extrude done')

    try:
        mp = model.Extension.CreateMassProperty()
        sz = mp.GetSize()
        print('[7] bbox = %.1f x %.1f x %.1f mm, volume = %.0f mm3'
              % (sz[0]*1000, sz[1]*1000, sz[2]*1000, mp.Volume*1e9))
    except Exception as e:
        print('[7] mass props failed:', e)

    prt = os.path.join(PARTS, 'model_01_Chassis.SLDPRT')
    print('[8] save SLDPRT ->', model.Extension.SaveAs3(prt, 0, 0, None, None, 0))
    stp = os.path.join(EXPORT, 'model_01_Chassis.step')
    print('[9] save STEP   ->', model.Extension.SaveAs3(stp, 0, 0, None, None, 0))
    print('DONE %.1fs' % (time.time()-t0))

try:
    main()
except Exception:
    traceback.print_exc()
