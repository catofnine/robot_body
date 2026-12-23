# -*- coding: utf-8 -*-
"""model_ stage0 v5 : NewDocument -> sw.ActiveDoc (instead of return value) -> sketch/extrude/save"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
EXPORT = os.path.join(OUT, 'export')
os.makedirs(PARTS, exist_ok=True)
os.makedirs(EXPORT, exist_ok=True)
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'


def show(title, fn):
    try:
        r = fn()
        print('  %-28s -> %s' % (title, r))
        return r
    except Exception as e:
        print('  %-28s -> FAIL %s: %s' % (title, type(e).__name__, str(e)[:80]))
        return None


def main():
    import win32com.client as w
    t0 = time.time()
    sw = w.Dispatch("SldWorks.Application")
    sw.Visible = True
    print('[1] dispatch ok  rev=%s' % sw.RevisionNumber)

    # 新建文档（返回值为通用 dispatch，丢弃）
    show('NewDocument', lambda: sw.NewDocument(TPL, 0, 0, 0) is not None)
    time.sleep(0.5)

    # 关键：用 ActiveDoc 取对象
    model = sw.ActiveDoc
    print('[2] ActiveDoc is None?', model is None)
    if model is None:
        raise RuntimeError('ActiveDoc None')

    show('GetTitle', lambda: model.GetTitle())
    show('GetType (1=part)', lambda: model.GetType())

    # 遍历特征
    def features():
        names = []
        f = model.FirstFeature()
        n = 0
        while f and n < 30:
            try:
                names.append((f.Name, f.GetTypeName2()))
            except Exception:
                names.append(('?', '?'))
            f = f.GetNextFeature()
            n += 1
        return names
    print('[3] features:'); res = show('FirstFeature loop', features); print('    ', res)

    planes = [nm for nm, tp in (res or []) if tp == 'RefPlane']
    if not planes:
        raise RuntimeError('no RefPlane found')
    nm = planes[0]
    show('SelectByID2 plane', lambda: model.Extension.SelectByID2(nm, 'PLANE', 0, 0, 0, False, 0, None, 0))
    show('InsertSketch', lambda: model.SketchManager.InsertSketch(True))
    sk = model.SketchManager
    hw, hh = 0.450, 0.350
    show('CreateLine1', lambda: sk.CreateLine(-hw, -hh, 0, hw, -hh, 0) is not None)
    show('CreateLine2', lambda: sk.CreateLine(hw, -hh, 0, hw, hh, 0) is not None)
    show('CreateLine3', lambda: sk.CreateLine(hw, hh, 0, -hw, hh, 0) is not None)
    show('CreateLine4', lambda: sk.CreateLine(-hw, hh, 0, -hw, -hh, 0) is not None)
    show('ExitSketch', lambda: sk.InsertSketch(True))

    show('Extrusion3', lambda: model.FeatureManager.FeatureExtrusion3(
        True, False, False, 0, 0, 0.180, 0.0,
        False, False, False, False, 0.0, 0.0,
        False, False, False, False,
        True, True, True, 0, 0.0, False) is not None)

    def bbox():
        mp = model.Extension.CreateMassProperty()
        sz = mp.GetSize()
        return '%.1f x %.1f x %.1f mm  vol %.0f mm3' % (sz[0]*1000, sz[1]*1000, sz[2]*1000, mp.Volume*1e9)
    print('[4] geometry:'); show('mass props', bbox)

    prt = os.path.join(PARTS, 'model_01_Chassis.SLDPRT')
    stp = os.path.join(EXPORT, 'model_01_Chassis.step')
    print('[5] save:')
    for tag, fn in (
        ('SaveAs3 sldprt', lambda: model.Extension.SaveAs3(prt, 0, 0, None, None, 0)),
        ('SaveAs  sldprt', lambda: model.Extension.SaveAs(prt, 0, 0, None, None)),
        ('SaveAs2 sldprt', lambda: model.Extension.SaveAs2(prt, 0, 1, None, None)),
    ):
        ok = show(tag, fn)
        if os.path.exists(prt):
            print('    FILE OK %.0f KB' % (os.path.getsize(prt)/1024.0))
        break
    for tag, fn in (
        ('SaveAs3 step', lambda: model.Extension.SaveAs3(stp, 0, 0, None, None, 0)),
        ('SaveAs  step', lambda: model.Extension.SaveAs(stp, 0, 0, None, None)),
    ):
        show(tag, fn)
        if os.path.exists(stp):
            print('    FILE OK %.0f KB' % (os.path.getsize(stp)/1024.0))
        break
    print('DONE %.1fs' % (time.time()-t0))


try:
    main()
except Exception:
    traceback.print_exc()
