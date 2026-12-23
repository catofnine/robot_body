# -*- coding: utf-8 -*-
"""验证 SolidWorks 装配控制：新建装配体 + 插入 3 个 STEP 零件"""
import os, time, traceback

OUT = r'E:\research\robot_body\output\model_'
PARTS = os.path.join(OUT, 'parts')
ASM_TPL = r'C:\ProgramData\SolidWorks\SOLIDWORKS 2024\templates\Asm_tpl.asmdot'
GUID = "{83A33D31-27C5-11CE-BFD4-00400513BB57}"
STEPS = [
    ('ColumnS1', os.path.join(PARTS, 'model_04_column_s1.step')),
    ('ColumnS2', os.path.join(PARTS, 'model_05_column_s2.step')),
    ('ColumnS3', os.path.join(PARTS, 'model_06_column_s3.step')),
]


def try_add(asm, path):
    """多种插入方式"""
    variants = [
        ('AddComponent5', lambda: asm.AddComponent5(path, 0, '', 0, '', False, (0.0, 0.0, 0.0))),
        ('AddComponent4', lambda: asm.AddComponent4(path, '', 0.0, 0.0, 0.0)),
        ('AddComponent3', lambda: asm.AddComponent3(path, '', 0.0, 0.0, 0.0)),
    ]
    for nm, fn in variants:
        try:
            r = fn()
            print('    %-14s -> %s' % (nm, r is not None))
            if r is not None:
                return nm, r
        except Exception as e:
            print('    %-14s -> FAIL %s' % (nm, type(e).__name__))
    return None, None


def main():
    from win32com.client import gencache
    mode = gencache.EnsureModule(GUID, 0, 32, 0)
    sw = mode.SldWorks()
    sw.Visible = True
    print('[1] app ok')

    if not os.path.exists(ASM_TPL):
        raise RuntimeError('asm template missing: ' + ASM_TPL)
    doc = sw.NewDocument(ASM_TPL, 0, 0, 0)
    print('[2] NewDocument ->', doc is not None)
    time.sleep(0.6)
    asm = sw.ActiveDoc
    print('[3] ActiveDoc title =', asm.GetTitle, ' type =', asm.GetType, '(2=assembly)')

    ok_count = 0
    for name, path in STEPS:
        if not os.path.exists(path):
            print('  %-10s STEP missing' % name)
            continue
        print('  insert %s' % name)
        how, comp = try_add(asm, path)
        if comp is not None:
            ok_count += 1
            time.sleep(0.5)
    print('[4] inserted %d / %d' % (ok_count, len(STEPS)))

    try:
        comps = asm.GetComponents(True)
        print('[5] GetComponents ->', len(comps) if comps else 0)
    except Exception as e:
        print('[5] GetComponents FAIL', type(e).__name__)

    try:
        print('[6] EditRebuild ->', asm.EditRebuild3())
    except Exception as e:
        print('[6] EditRebuild FAIL', type(e).__name__)

    # 尝试保存（预计可能失败，宏桥之前报 22）
    target = os.path.join(OUT, 'assembly', 'model_04_column.SLDASM')
    job = os.path.join(OUT, 'vba_job.txt')
    macro = os.path.join(OUT, 'model_save.swp')
    with open(job, 'w') as f:
        f.write(target + '\n')
    try:
        entry = None
        lst = sw.GetMacroMethods(macro, 1)
        entry = lst[0] if lst else 'model_save1.main'
        print('[7] macro entry:', entry)
        r = sw.RunMacro2(macro, entry, 0, 0)
        print('    RunMacro2 ->', r)
        time.sleep(1.2)
    except Exception as e:
        print('[7] macro FAIL', type(e).__name__)
    print('[8] SLDASM exists:', os.path.exists(target))
    print('DONE')


try:
    main()
except Exception:
    traceback.print_exc()
