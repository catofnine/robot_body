# -*- coding: utf-8 -*-
"""枚举所有 RunMacro 调用组合，找出能真正保存的那个"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
JOB = os.path.join(OUT, 'vba_job.txt')
MACRO = os.path.join(OUT, 'model_save.swp')
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'
GUID = "{83A33D31-27C5-11CE-BFD4-00400513BB57}"
TARGET = os.path.join(PARTS, 'probe_save.SLDPRT')


def main():
    from win32com.client import gencache
    mod = gencache.EnsureModule(GUID, 0, 32, 0)
    sw = mod.SldWorks()
    sw.Visible = True

    # 建一个简单零件（100x100x100）
    sw.NewDocument(TPL, 0, 0, 0)
    time.sleep(0.4)
    model = sw.ActiveDoc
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
    print('[1] test part built, title =', model.GetTitle)

    # 写目标路径
    if os.path.exists(TARGET):
        os.remove(TARGET)
    with open(JOB, 'w') as f:
        f.write(TARGET + '\n')
    print('[2] job file written ->', TARGET)

    # 枚举调用组合
    entries = ['model_save1.main', 'model_save1', 'main', 'Main']
    combos = []
    for e in entries:
        for opt in (0, 1, 2):
            combos.append(('RunMacro2/%s/opt%d' % (e, opt), 'r2', e, opt))
        combos.append(('RunMacro/%s' % e, 'r1', e, 0))

    for tag, kind, entry, opt in combos:
        ok = None
        try:
            if kind == 'r2':
                ok = sw.RunMacro2(MACRO, entry, opt, 0)
            else:
                ok = sw.RunMacro(MACRO, entry)
        except Exception as e:
            ok = 'EXC:' + type(e).__name__
        time.sleep(0.8)
        hit = os.path.exists(TARGET)
        print('  %-26s -> %-22s  file=%s' % (tag, ok, hit))
        if hit:
            print('  ★★★ SUCCESS with', tag, ' size=%.0f KB' % (os.path.getsize(TARGET)/1024.0))
            break


try:
    main()
except Exception:
    traceback.print_exc()
