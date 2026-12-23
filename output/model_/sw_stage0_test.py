# -*- coding: utf-8 -*-
"""model_ 阶段0：SolidWorks COM 连通性 + 首件建模测试
   建立 900x700x180 底盘壳（拉伸 + 抽壳），保存 SLDPRT 并导出 STEP
   SolidWorks 内部单位是米，所有尺寸 /1000
"""
import os, sys, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
EXPORT = os.path.join(OUT, 'export')
os.makedirs(PARTS, exist_ok=True)
os.makedirs(EXPORT, exist_ok=True)

def main():
    import win32com.client as w
    t0 = time.time()
    sw = w.Dispatch("SldWorks.Application")
    sw.Visible = True
    print("[1] COM connected  %.1f s" % (time.time()-t0))
    print("    revision:", sw.RevisionNumber)

    # 模板（用 ASCII 名，规避 COM 传中文路径的问题）
    tpl = os.environ.get('SW_PART_TPL',
                         r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Part_tpl.prtdot')
    print("[2] part template:", tpl)
    if not os.path.exists(tpl):
        raise RuntimeError("template not found: " + tpl)

    model = sw.NewDocument(tpl, 0, 0, 0)
    if model is None:
        raise RuntimeError("NewDocument failed")
    print("[3] new part created")

    # 草图：矩形 900 x 700 (m)
    model.Extension.SelectByID2("Front Plane", "PLANE", 0, 0, 0, False, 0, None, 0)
    model.SketchManager.InsertSketch(True)
    sk = model.SketchManager
    w_, h_ = 0.900/2, 0.700/2
    sk.CreateLine(-w_, -h_, 0,  w_, -h_, 0)
    sk.CreateLine( w_, -h_, 0,  w_,  h_, 0)
    sk.CreateLine( w_,  h_, 0, -w_,  h_, 0)
    sk.CreateLine(-w_,  h_, 0, -w_, -h_, 0)
    sk.InsertSketch(True)
    print("[4] sketch done")

    # 拉伸 180 mm
    fm = model.FeatureManager
    try:
        fm.FeatureExtrusion3(True, False, False, 0, 0, 0.180, 0.0,
                             False, False, False, False,
                             0.0, 0.0, False, False, False, False,
                             True, True, True, 0, 0.0, False)
        print("[5] extrusion OK")
    except Exception as e:
        print("[5] FeatureExtrusion3 failed:", e)
        raise

    # 抽壳 4 mm，去掉顶面
    try:
        model.ClearSelection2(True)
        model.Extension.SelectByRay(0, 0, 0.180, 0, 0, -1, 0.001, 2, False, 0, 0)
        fm.InsertShell(0.004)
        print("[6] shell OK")
    except Exception as e:
        print("[6] shell failed (continue):", e)

    # 保存
    prt = os.path.join(PARTS, 'model_01_Chassis.SLDPRT')
    ok = model.Extension.SaveAs3(prt, 0, 0, None, None, 0)
    print("[7] saved:", prt, "ok=", ok)

    # 导出 STEP
    stp = os.path.join(EXPORT, 'model_01_Chassis.step')
    ok2 = model.Extension.SaveAs3(stp, 0, 0, None, None, 0)
    print("[8] exported STEP:", stp, "ok=", ok2)

    # 读取质量属性做核对
    try:
        mp = model.Extension.CreateMassProperty()
        print("[9] volume = %.0f mm3" % (mp.Volume*1e9))
        print("    bbox  = %.1f x %.1f x %.1f mm" % (mp.GetSize() [0]*1000, mp.GetSize()[1]*1000, mp.GetSize()[2]*1000))
    except Exception as e:
        print("[9] mass props failed:", e)

    print("DONE in %.1f s" % (time.time()-t0))

try:
    main()
except Exception:
    traceback.print_exc()
