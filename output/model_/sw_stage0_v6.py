# -*- coding: utf-8 -*-
"""model_ stage0 v6 : ActiveDoc + property-style calls + Chinese plane literal"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
EXPORT = os.path.join(OUT, 'export')
os.makedirs(PARTS, exist_ok=True)
os.makedirs(EXPORT, exist_ok=True)
TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot'
FRONT = u'\u524d\u89c6\u57fa\u51c6\u9762'   # 前视基准面


def show(t, fn):
    try:
        r = fn()
        print('  %-26s -> %s' % (t, r))
        return r
    except Exception as e:
        print('  %-26s -> FAIL %s' % (t, type(e).__name__))
        return None


def main():
    import win32com.client as w
    t0 = time.time()
    sw = w.Dispatch("SldWorks.Application")
    sw.Visible = True
    print('[1] dispatch rev=%s' % sw.RevisionNumber)
    show('NewDocument', lambda: sw.NewDocument(TPL, 0, 0, 0) is not None)
    time.sleep(0.5)
    model = sw.ActiveDoc
    if model is None:
        raise RuntimeError('ActiveDoc None')
    print('[2] ActiveDoc ok')

    # 属性式调用
    print('[3] title =', show('GetTitle', lambda: model.GetTitle))
    print('    type  =', show('GetType', lambda: model.GetType))

    # FirstFeature 两种写法都试
    feat = show('FirstFeature()', lambda: model.FirstFeature())
    if feat is None:
        feat = show('FirstFeature', lambda: model.FirstFeature)
    names = []
    if feat is not None:
        f = feat
        n = 0
        while f is not None and n < 30:
            try:
                names.append((f.Name, f.GetTypeName2))
            except Exception:
                try:
                    names.append((f.Name, f.GetTypeName2()))
                except Exception:
                    names.append(('?', '?'))
            f = f.GetNextFeature
            n += 1
    print('[4] features:', names)

    # 选平面：先用中文字面量，退回遍历结果
    cand = [FRONT] + [nm for nm, tp in names if tp == 'RefPlane']
    picked = None
    for nm in cand:
        ok = show('select %s' % nm, lambda nm=nm: model.Extension.SelectByID2(
            nm, 'PLANE', 0, 0, 0, False, 0, None, 0))
        if ok:
            picked = nm
            break
    if not picked:
        raise RuntimeError('no plane selectable')
    print('[5] plane =', picked)

    show('InsertSketch', lambda: model.SketchManager.InsertSketch(True))
    sk = model.SketchManager
    hw, hh = 0.450, 0.350
    show('line1', lambda: sk.CreateLine(-hw, -hh, 0, hw, -hh, 0) is not None)
    show('line2', lambda: sk.CreateLine(hw, -hh, 0, hw, hh, 0) is not None)
    show('line3', lambda: sk.CreateLine(hw, hh, 0, -hw, hh, 0) is not None)
    show('line4', lambda: sk.CreateLine(-hw, hh, 0, -hw, -hh, 0) is not None)
    show('exitSketch', lambda: sk.InsertSketch(True))

    show('Extrusion3', lambda: model.FeatureManager.FeatureExtrusion3(
        True, False, False, 0, 0, 0.180, 0.0,
        False, False, False, False, 0.0, 0.0,
        False, False, False, False,
        True, True, True, 0, 0.0, False) is not None)

    def bbox():
        mp = model.Extension.CreateMassProperty()
        sz = mp.GetSize
        return '%.1f x %.1f x %.1f mm  vol %.0f mm3' % (sz[0]*1000, sz[1]*1000, sz[2]*1000, mp.Volume*1e9)
    print('[6] geom:', show('massprops', bbox))

    prt = os.path.join(PARTS, 'model_01_Chassis.SLDPRT')
    show('SaveAs3', lambda: model.Extension.SaveAs3(prt, 0, 0, None, None, 0))
    print('    sldprt exists:', os.path.exists(prt), os.path.getsize(prt) if os.path.exists(prt) else 0)
    if not os.path.exists(prt):
        show('SaveAs', lambda: model.Extension.SaveAs(prt, 0, 0, None, None))
        print('    sldprt exists:', os.path.exists(prt))
    print('DONE %.1fs' % (time.time()-t0))


try:
    main()
except Exception:
    traceback.print_exc()
