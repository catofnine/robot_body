# -*- coding: utf-8 -*-
"""SAVE 模式测试：COM 建零件 + VBA 宏保存 SLDPRT"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
JOB = os.path.join(OUT, 'vba_job.txt')
MACRO = os.path.join(OUT, 'model_save.swp')
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'
GUID = "{83A33D31-27C5-11CE-BFD4-00400513BB57}"
TARGET = os.path.join(PARTS, 'probe_save_test.SLDPRT')


def main():
    from win32com.client import gencache
    t0 = time.time()
    mod = gencache.EnsureModule(GUID, 0, 32, 0)
    sw = mod.SldWorks()
    sw.Visible = True
    print('[1] app ok', flush=True)

    sw.NewDocument(TPL, 0, 0, 0)
    time.sleep(0.5)
    model = sw.ActiveDoc
    print('[2] part:', model.GetTitle, flush=True)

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
    planes[0].Select2(False, 0)
    model.SketchManager.InsertSketch(True)
    sk = model.SketchManager
    sk.CreateLine(-0.05, -0.05, 0, 0.05, -0.05, 0)
    sk.CreateLine(0.05, -0.05, 0, 0.05, 0.05, 0)
    sk.CreateLine(0.05, 0.05, 0, -0.05, 0.05, 0)
    sk.CreateLine(-0.05, 0.05, 0, -0.05, -0.05, 0)
    sk.InsertSketch(True)
    model.FeatureManager.FeatureExtrusion3(
        True, False, False, 0, 0, 0.100, 0.0,
        False, False, False, False, 0.0, 0.0,
        False, False, False, False,
        True, True, True, 0, 0.0, False)
    print('[3] geometry built', flush=True)

    if os.path.exists(TARGET):
        os.remove(TARGET)
    with open(JOB, 'w') as f:
        f.write('SAVE\n')
        f.write(TARGET + '\n')
    print('[4] job written ->', TARGET, flush=True)

    try:
        r = sw.RunMacro2(MACRO, '', 0, 0)
        print('[5] RunMacro2 ->', r, flush=True)
    except Exception as e:
        print('[5] RunMacro2 FAIL', type(e).__name__, flush=True)
    time.sleep(2.0)
    ok = os.path.exists(TARGET)
    print('[6] SLDPRT exists:', ok, os.path.getsize(TARGET) if ok else 0, flush=True)
    print('DONE %.1fs' % (time.time()-t0), flush=True)


try:
    main()
except Exception:
    traceback.print_exc()
