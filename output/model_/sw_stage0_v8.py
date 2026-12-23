# -*- coding: utf-8 -*-
"""model_ stage0 v8 : typed app via gencache.EnsureModule -> typed Extension -> save"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
EXPORT = os.path.join(OUT, 'export')
os.makedirs(PARTS, exist_ok=True)
os.makedirs(EXPORT, exist_ok=True)
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'
GUID = "{83A33D31-27C5-11CE-BFD4-00400513BB57}"


def main():
    from win32com.client import gencache
    t0 = time.time()
    mod = gencache.EnsureModule(GUID, 0, 32, 0)
    sw = mod.SldWorks()                      # 类型化的应用对象
    sw.Visible = True
    print('[1] typed app ok')

    sw.NewDocument(TPL, 0, 0, 0)
    time.sleep(0.5)
    model = sw.ActiveDoc                     # 应为 IModelDoc2
    print('[2] ActiveDoc:', type(model).__name__ if model is not None else None)
    print('    title:', model.GetTitle, ' type:', model.GetType)

    planes = []
    f = model.FirstFeature
    n = 0
    while f is not None and n < 40:
        try:
            if f.GetTypeName2 == 'RefPlane':
                planes.append(f)
        except Exception:
            pass
        f = f.GetNextFeature
        n += 1
    print('[3] planes:', len(planes))
    print('[4] Select2:', planes[0].Select2(False, 0))

    model.SketchManager.InsertSketch(True)
    sk = model.SketchManager
    hw, hh = 0.450, 0.350
    sk.CreateLine(-hw, -hh, 0, hw, -hh, 0)
    sk.CreateLine(hw, -hh, 0, hw, hh, 0)
    sk.CreateLine(hw, hh, 0, -hw, hh, 0)
    sk.CreateLine(-hw, hh, 0, -hw, -hh, 0)
    sk.InsertSketch(True)
    print('[5] sketch done')

    try:
        r = model.FeatureManager.FeatureExtrusion3(
            True, False, False, 0, 0, 0.180, 0.0,
            False, False, False, False, 0.0, 0.0,
            False, False, False, False,
            True, True, True, 0, 0.0, False)
        print('[6] extrusion ok:', r is not None)
    except Exception as e:
        print('[6] extrusion FAIL', type(e).__name__)

    ext = model.Extension
    print('[7] Extension type:', type(ext).__name__ if ext is not None else None)
    try:
        mp = ext.CreateMassProperty()
        sz = mp.GetSize
        if callable(sz):
            sz = sz()
        print('[8] bbox %.1f x %.1f x %.1f mm  vol %.0f mm3'
              % (sz[0]*1000, sz[1]*1000, sz[2]*1000, mp.Volume*1e9))
    except Exception as e:
        print('[8] massprops FAIL', type(e).__name__, str(e)[:60])

    prt = os.path.join(PARTS, 'model_01_Chassis.SLDPRT')
    stp = os.path.join(EXPORT, 'model_01_Chassis.step')
    print('[9] saving:')
    saved = False
    for tag, fn in (('SaveAs3', lambda: ext.SaveAs3(prt, 0, 0, None, None, 0)),
                    ('SaveAs',  lambda: ext.SaveAs(prt, 0, 0, None, None)),
                    ('SaveAs2', lambda: ext.SaveAs2(prt, 0, 1, None, None))):
        try:
            r = fn()
            print('   %-8s -> %s' % (tag, r))
        except Exception as e:
            print('   %-8s -> FAIL %s' % (tag, type(e).__name__))
        if os.path.exists(prt):
            print('   FILE OK %.0f KB' % (os.path.getsize(prt)/1024.0))
            saved = True
            break
    if saved:
        try:
            ext.SaveAs3(stp, 0, 0, None, None, 0)
            print('[10] STEP:', os.path.exists(stp), os.path.getsize(stp) if os.path.exists(stp) else 0)
        except Exception as e:
            print('[10] STEP FAIL', type(e).__name__)
    print('DONE %.1fs' % (time.time()-t0))


try:
    main()
except Exception:
    traceback.print_exc()
