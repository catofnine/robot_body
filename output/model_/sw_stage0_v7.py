# -*- coding: utf-8 -*-
"""model_ stage0 v7 : feature-object selection + sketch + extrude + save variants"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
EXPORT = os.path.join(OUT, 'export')
os.makedirs(PARTS, exist_ok=True)
os.makedirs(EXPORT, exist_ok=True)
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'


def main():
    import win32com.client as w
    t0 = time.time()
    sw = w.Dispatch("SldWorks.Application")
    sw.Visible = True
    sw.NewDocument(TPL, 0, 0, 0)
    time.sleep(0.5)
    model = sw.ActiveDoc
    print('[1] part:', model.GetTitle, 'type', model.GetType)

    # 收集 RefPlane 特征对象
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
    print('[2] RefPlane objects:', len(planes))
    if not planes:
        raise RuntimeError('no plane')

    ok = planes[0].Select2(False, 0)
    print('[3] Select2 ->', ok)
    if not ok:
        ok = planes[1].Select2(True, 0)
        print('    retry Select2 ->', ok)
    if not ok:
        raise RuntimeError('select failed')

    model.SketchManager.InsertSketch(True)
    print('[4] sketch opened')
    sk = model.SketchManager
    hw, hh = 0.450, 0.350
    sk.CreateLine(-hw, -hh, 0, hw, -hh, 0)
    sk.CreateLine(hw, -hh, 0, hw, hh, 0)
    sk.CreateLine(hw, hh, 0, -hw, hh, 0)
    sk.CreateLine(-hw, hh, 0, -hw, -hh, 0)
    sk.InsertSketch(True)
    print('[5] sketch closed')

    try:
        r = model.FeatureManager.FeatureExtrusion3(
            True, False, False, 0, 0, 0.180, 0.0,
            False, False, False, False, 0.0, 0.0,
            False, False, False, False,
            True, True, True, 0, 0.0, False)
        print('[6] extrusion ->', r)
    except Exception as e:
        print('[6] extrusion FAIL', type(e).__name__, str(e)[:100])

    try:
        mp = model.Extension.CreateMassProperty()
        sz = mp.GetSize
        if callable(sz):
            sz = sz()
        print('[7] bbox %.1f x %.1f x %.1f mm   vol %.0f mm3'
              % (sz[0]*1000, sz[1]*1000, sz[2]*1000, mp.Volume*1e9))
    except Exception as e:
        print('[7] massprops FAIL', type(e).__name__)

    prt = os.path.join(PARTS, 'model_01_Chassis.SLDPRT')
    stp = os.path.join(EXPORT, 'model_01_Chassis.step')
    print('[8] save attempts:')
    for tag, fn in (
        ('SaveAs3', lambda: model.Extension.SaveAs3(prt, 0, 0, None, None, 0)),
        ('SaveAs',  lambda: model.Extension.SaveAs(prt, 0, 0, None, None)),
        ('SaveAs2', lambda: model.Extension.SaveAs2(prt, 0, 1, None, None)),
        ('Save',    lambda: model.Save3(1, 0, 0)),
    ):
        try:
            r = fn()
            print('   %-9s -> %s  exists=%s' % (tag, r, os.path.exists(prt)))
            if os.path.exists(prt):
                print('   OK %.0f KB' % (os.path.getsize(prt)/1024.0))
                break
        except Exception as e:
            print('   %-9s -> FAIL %s' % (tag, type(e).__name__))
    if os.path.exists(prt):
        try:
            model.Extension.SaveAs3(stp, 0, 0, None, None, 0)
            print('[9] STEP exists:', os.path.exists(stp))
        except Exception as e:
            print('[9] STEP FAIL', type(e).__name__)
    print('DONE %.1fs' % (time.time()-t0))


try:
    main()
except Exception:
    traceback.print_exc()
