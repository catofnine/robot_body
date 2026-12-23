# -*- coding: utf-8 -*-
"""model_ stage1 : COM 建几何 + VBA 宏桥保存  —— 首件 model_01_Chassis"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
EXPORT = os.path.join(OUT, 'export')
JOB = os.path.join(OUT, 'vba_job.txt')
MACRO = os.path.join(OUT, 'model_save.swp')
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'
GUID = "{83A33D31-27C5-11CE-BFD4-00400513BB57}"


def macro_entry(sw):
    """查出宏里真实的入口过程名，如 model_save1.main"""
    try:
        lst = sw.GetMacroMethods(MACRO, 1)
        if lst:
            return lst[0]
    except Exception:
        pass
    return 'model_save1.main'


def save_via_macro(sw, target):
    """写 vba_job.txt 后调用 model_save.swp 保存"""
    with open(JOB, 'w') as f:
        f.write(target + '\n')
    entry = macro_entry(sw)
    ok = False
    try:
        ok = sw.RunMacro2(MACRO, entry, 0, 0)
        print('    RunMacro2(%s) -> %s' % (entry, ok))
    except Exception as e:
        print('    RunMacro2 FAIL', type(e).__name__)
    time.sleep(1.2)
    exists = os.path.exists(target)
    print('    file exists=%s%s' % (exists,
          (' %.0f KB' % (os.path.getsize(target)/1024.0)) if exists else ''))
    return exists


def main():
    from win32com.client import gencache
    t0 = time.time()
    print('[0] macro exists:', os.path.exists(MACRO), MACRO)
    if not os.path.exists(MACRO):
        raise RuntimeError('model_save.swp not found — 请确认宏已保存到该路径')

    mod = gencache.EnsureModule(GUID, 0, 32, 0)
    sw = mod.SldWorks()
    sw.Visible = True

    sw.NewDocument(TPL, 0, 0, 0)
    time.sleep(0.4)
    model = sw.ActiveDoc
    if model is None:
        raise RuntimeError('ActiveDoc None')

    # 基准面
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
    if not planes:
        raise RuntimeError('no RefPlane')
    ok = planes[0].Select2(False, 0)
    print('[1] plane selected:', ok)

    # 草图 900 x 700
    model.SketchManager.InsertSketch(True)
    sk = model.SketchManager
    hw, hh = 0.450, 0.350
    sk.CreateLine(-hw, -hh, 0, hw, -hh, 0)
    sk.CreateLine(hw, -hh, 0, hw, hh, 0)
    sk.CreateLine(hw, hh, 0, -hw, hh, 0)
    sk.CreateLine(-hw, hh, 0, -hw, -hh, 0)
    sk.InsertSketch(True)
    print('[2] sketch done')

    # 拉伸 180
    r = model.FeatureManager.FeatureExtrusion3(
        True, False, False, 0, 0, 0.180, 0.0,
        False, False, False, False, 0.0, 0.0,
        False, False, False, False,
        True, True, True, 0, 0.0, False)
    print('[3] extrusion:', r is not None)

    # 保存 SLDPRT
    prt = os.path.join(PARTS, 'model_01_Chassis.SLDPRT')
    print('[4] save SLDPRT via macro')
    a = save_via_macro(sw, prt)

    # 导出 STEP
    stp = os.path.join(EXPORT, 'model_01_Chassis.step')
    print('[5] export STEP via macro')
    b = save_via_macro(sw, stp)

    print('RESULT sldprt=%s step=%s  %.1fs' % (a, b, time.time() - t0))


try:
    main()
except Exception:
    traceback.print_exc()
