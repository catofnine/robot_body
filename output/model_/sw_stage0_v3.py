# -*- coding: utf-8 -*-
"""model_ 阶段0 v3：EnsureModule + CastTo + 草图/拉伸 + 多种保存方式 */
import os, time, traceback
OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT,'parts'); EXPORT = os.path.join(OUT,'export')
os.makedirs(PARTS, exist_ok=True); os.makedirs(EXPORT, exist_ok=True)
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'
GUID = "{83A33D31-27C5-11CE-BFD4-00400513BB57}"

def try_save(model, path):
    from win32com.client import VARIANT
    import pythoncom
    attempts = [
        ('SaveAs3 short', lambda: model.Extension.SaveAs3(path, 0, 0, None, None, 0)),
        ('SaveAs',       lambda: model.Extension.SaveAs(path, 0, 0, None, None)),
        ('SaveAs2',      lambda: model.Extension.SaveAs2(path, 0, 1, None, None)),
        ('SaveAs4',      lambda: model.Extension.SaveAs4(path, 0, 1, None, None, None)),
    ]
    for nm, fn in attempts:
        try:
            r = fn()
            print('    %-14s -> %s' % (nm, r))
            if os.path.exists(path):
                print('    ✓ 文件已生成: %.0f KB' % (os.path.getsize(path)/1024.0))
                return True
        except Exception as e:
            print('    %-14s -> FAIL %s' % (nm, type(e).__name__))
    return False

def main():
    from win32com.client import gencache, CastTo
    t0 = time.time()
    mod = gencache.EnsureModule(GUID, 0, 32, 0)
    sw = mod.SldWorks()
    sw.Visible = True
    print('[1] typelib + SldWorks OK  rev=%s' % sw.RevisionNumber)

    model = sw.NewDocument(TPL, 0, 0, 0)
    if model is None:
        raise RuntimeError('NewDocument failed')
    model = CastTo(model, 'ModelDoc2')       # ← 关键：转成早期绑定对象
    print('[2] part created + cast to ModelDoc2')

    planes = []
    f = model.FirstFeature()
    n = 0
    while f and n < 30:
        try:
            if f.GetTypeName2() == 'RefPlane':
                planes.append(f.Name)
        except Exception:
            pass
        f = f.GetNextFeature(); n += 1
    print('[3] planes:', planes)

    nm = planes[0]
    ok = model.Extension.SelectByID2(nm, 'PLANE', 0, 0, 0, False, 0, None, 0)
    print('[4] select plane "%s" -> %s' % (nm, ok))
    if not ok:
        raise RuntimeError('plane select failed')

    model.SketchManager.InsertSketch(True)
    sk = model.SketchManager
    hw, hh = 0.450, 0.350
    sk.CreateLine(-hw,-hh,0,  hw,-hh,0)
    sk.CreateLine( hw,-hh,0,  hw, hh,0)
    sk.CreateLine( hw, hh,0, -hw, hh,0)
    sk.CreateLine(-hw, hh,0, -hw,-hh,0)
    sk.InsertSketch(True)
    print('[5] sketch done')

    model.FeatureManager.FeatureExtrusion3(
        True, False, False, 0, 0, 0.180, 0.0,
        False, False, False, False, 0.0, 0.0,
        False, False, False, False,
        True, True, True, 0, 0.0, False)
    print('[6] extrude done')

    try:
        mp = model.Extension.CreateMassProperty()
        sz = mp.GetSize()
        print('[7] bbox %.1f x %.1f x %.1f mm  vol %.0f mm3'
              % (sz[0]*1000, sz[1]*1000, sz[2]*1000, mp.Volume*1e9))
    except Exception as e:
        print('[7] mass props fail:', type(e).__name__)

    print('[8] saving SLDPRT:')
    try_save(model, os.path.join(PARTS, 'model_01_Chassis.SLDPRT'))
    print('[9] saving STEP:')
    try_save(model, os.path.join(EXPORT, 'model_01_Chassis.step'))
    print('DONE %.1fs' % (time.time()-t0))

try:
    main()
except Exception:
    traceback.print_exc()
