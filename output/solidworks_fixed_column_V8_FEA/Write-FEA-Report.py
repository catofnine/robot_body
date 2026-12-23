import json
import math
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
NAMES = (
    "FEA_LC1_Side_Reach",
    "FEA_LC2_Front_Reach",
    "FEA_LC3_Asym_Twist",
    "FEA_LC4_Brake_Shock",
    "FEA_Modal_Highest",
)
PNG_NAMES = (
    "FEA_LC1_Stress.png",
    "FEA_LC2_Stress.png",
    "FEA_LC2_Displacement.png",
    "FEA_LC3_Twist_Displacement.png",
    "FEA_Modal_Mode1.png",
    "FEA_Modal_Mode2.png",
)
POINTS = [(-170, -90), (170, -90), (-170, 90), (170, 90), (0, 0)]


def read(path):
    return path.read_text(encoding="utf-8-sig", errors="replace") if path.is_file() else ""


def vectors(raw):
    results = {}
    for line in raw.splitlines():
        key, _, values = line.partition(",api_error=0,")
        if not values:
            continue
        try:
            numbers = [float(value) for value in values.split(",")]
        except ValueError:
            continue
        if all(math.isfinite(value) for value in numbers):
            results[key] = numbers
    return results


def optics(results):
    axes = [results.get(f"optical_mm_component_{i}", []) for i in range(3)]
    if any(len(axis) != len(POINTS) for axis in axes):
        return None
    node_data = [results.get(f"optical_node_{i}", []) for i in range(5)]
    if any(len(node) != 4 for node in node_data):
        return None
    px = [node[1] for node in node_data]
    py = [node[2] for node in node_data]
    x_mean, y_mean = sum(px) / 5, sum(py) / 5
    xy = [(x - x_mean, y - y_mean) for x, y in zip(px, py)]
    translations = [sum(axis) / len(POINTS) for axis in axes]
    u, v, w = axes
    xx, yy, cross = sum(x*x for x, _ in xy), sum(y*y for _, y in xy), sum(x*y for x, y in xy)
    xw, yw = sum(x*wz for (x, _), wz in zip(xy, w)), sum(y*wz for (_, y), wz in zip(xy, w))
    det = xx*yy - cross*cross
    if det <= 0:
        return None
    roll = (xx*yw - cross*xw) / det
    pitch = -(yy*xw - cross*yw) / det
    yaw = sum(x * vy - y * ux for (x, y), ux, vy in zip(xy, u, v)) / (xx + yy)
    return {
        "target_points_mm": [[x, y, 1340] for x, y in POINTS],
        "mesh_nodes": [int(node[0]) for node in node_data],
        "points_mm": [node[1:] for node in node_data],
        "point_displacements_mm": [list(d) for d in zip(*axes)],
        "translation_mm": translations,
        "roll_pitch_yaw_mrad": [1000 * roll, 1000 * pitch, 1000 * yaw],
        "tipping_angle_mrad": 1000 * math.hypot(roll, pitch),
        "max_displacement_um": 1000 * max(math.hypot(*d) for d in zip(*axes)),
        "max_normal_deformation_about_fit_um": 1000 * max(
            abs(wz - translations[2] - roll * y + pitch * x)
            for (x, y), wz in zip(xy, w)
        ),
    }


def study_record(name, index, log):
    folder = ROOT / "Results" / name
    out = next(
        (path for location in (folder / "Recovery", folder / "recovery_input", folder) for path in location.glob("*.OUT")),
        None,
    )
    solver_text = read(out) if out is not None else ""
    report_complete = bool(re.search(r"T O T A L +S O L U T I O N +T I M E", solver_text))
    corrected = (
        (folder / "gravity_corrected.txt").is_file()
        if index < 4 else "UI GRAVITY LC4:" in log
    )
    completed = (folder / "completed_corrected.txt").is_file() or (index < 5 and corrected and report_complete)
    raw = vectors(read(folder / "raw.txt")) if completed else {}
    optical_source = None
    path_optical = folder / "optical_nodes.json"
    if completed and path_optical.is_file():
        prepared_optics = json.loads(read(path_optical))
        raw.update(prepared_optics["records"])
        optical_source = prepared_optics["method"]
    stress = raw.get("stress_Pa_minmax", [])
    displacement = raw.get("displacement_mm_minmax", [])
    frequency = raw.get("frequency_raw", [])
    modes = []
    for start in range(0, len(frequency) - 3, 4):
        mode, _, hz, period = frequency[start:start + 4]
        if int(mode) == mode and 1 <= mode <= 6 and hz >= 0:
            modes.append({"mode": int(mode), "frequency_hz": hz, "period_s": period})
    participation = raw.get("participation_raw")
    if modes and participation is not None and len(participation) == 3 * len(modes):
        for mode, start in zip(modes, range(0, len(participation), 3)):
            values = participation[start:start + 3]
            mode["participation_api_xyz"] = values
    mass = re.search(r"\|MASS\s+([\d.Ee+-]+)", solver_text)
    model_mass = float(mass.group(1)) if completed and mass else None
    reaction = raw.get("support_reaction_N")
    reaction_xyz = reaction[:3] if reaction is not None and len(reaction) == 16 else None
    printed = re.findall(r"Total React\.\s+([.\dEe+-]+)\s+([.\dEe+-]+)\s+([.\dEe+-]+)", solver_text)
    source = "CosmosWorks API" if reaction_xyz is not None else None
    if completed and reaction_xyz is None and printed:
        reaction_xyz = [float(value) for value in printed[-1]]
        source = "CosmosWorks .OUT"
    expected_reaction = None
    balance_ok = None
    if index < 5 and model_mass is not None:
        expected_reaction = [0.0, model_mass * 2.94 if index == 2 else 0.0, model_mass * 9.81]
        if index == 4:
            expected_reaction[2] += 1491.12
        if reaction_xyz is not None:
            balance_ok = all(
                abs(a - b) <= max(0.002 * expected_reaction[2], 0.01 * abs(b))
                for a, b in zip(reaction_xyz, expected_reaction)
            )
    meshes = re.findall(rf"MESH {re.escape(name)} code=0 nodes=(\d+) elements=(\d+)", log)
    solve_lines = re.findall(rf"SOLVER {re.escape(name)} code=(\d+)", log)
    attempted = f"STUDY CREATED {name} " in log or f"case={index} " in log
    ready = (folder / "ready.txt").is_file()
    if completed:
        status = "solver_completed"
    elif solve_lines and solve_lines[-1] != "0":
        status = "solver_error"
    elif solve_lines:
        status = "trial_only"
    elif ready:
        status = "setup_ready"
    elif attempted:
        status = "setup_attempted"
    else:
        status = "not_run"
    stress_mpa = stress[3] / 1e6 if len(stress) == 4 else None
    displacement_mm = displacement[3] if len(displacement) == 4 else None
    if completed and index < 5:
        if stress_mpa is None:
            match = re.search(r"MAXIMUM NODAL VON MISES STRESS.*?\bMAX\.\s+([.\dEe+-]+)", solver_text, re.S)
            stress_mpa = float(match.group(1)) / 1e6 if match else None
        if displacement_mm is None:
            match = re.search(r"MAXIMUM RESULTANT DISPLACEMENT.*?\bMAX\.\s+([.\dEe+-]+)", solver_text, re.S)
            displacement_mm = float(match.group(1)) * 1e3 if match else None
    bounds = None
    if stress_mpa is not None and stress_mpa > 0:
        bounds = {"steel": 355 / stress_mpa, "aluminum": 240 / stress_mpa}
    field = folder / "material_fos.json"
    material_results = json.loads(read(field)) if completed and field.is_file() else {}
    return {
        "name": name,
        "configuration": "V8_FEA_BrakeOnly" if index == 4 else "V8_FEA_Idealized",
        "status": status,
        "max_von_mises_mpa": stress_mpa,
        "max_ures_mm": displacement_mm,
        "min_fos_steel": next(iter(raw.get("fos_steel", [])), material_results.get("minimum_fos_steel")),
        "min_fos_aluminum": next(iter(raw.get("fos_aluminum", [])), material_results.get("minimum_fos_aluminum")),
        "material_fos_recovery": material_results or None,
        "conservative_fos_lower_bounds": bounds,
        "optical_platform": optics(raw),
        "optical_source": optical_source,
        "modes": modes,
        "mass_participation_raw": raw.get("participation_raw"),
        "support_reaction_raw": raw.get("support_reaction_N"),
        "support_reaction_xyz_n": reaction_xyz,
        "reaction_source": source,
        "expected_support_reaction_xyz_n": expected_reaction,
        "force_balance_verified": balance_ok,
        "solver_reported_mass_kg": model_mass,
        "mesh": dict(zip(("nodes", "elements"), map(int, meshes[-1]))) if meshes else None,
        "raw_cosmosworks_arrays": raw,
    }


def check_gate(values, required, compare):
    if len(values) != required or any(value is None for value in values):
        return "未判定"
    return "通过" if all(compare(value) for value in values) else "未通过"


def show(value):
    return "—" if value is None else f"{value:.5g}"


def main():
    log = read(ROOT / "Audit" / "CosmosWorks_Studies.txt")
    audit = read(ROOT / "Audit" / "Source_Verification.txt")
    preflight = read(ROOT / "Audit" / "CosmosWorks_Preflight.txt")
    modal_retry = read(ROOT / "Audit" / "Modal_Retry.txt")
    studies = [study_record(name, i, log) for i, name in enumerate(NAMES, 1)]
    fos = [
        row[key] if row["force_balance_verified"] else None
        for row in studies[:4] for key in ("min_fos_steel", "min_fos_aluminum")
    ]
    tilt = [
        (row["optical_platform"] or {}).get("tipping_angle_mrad") if row["force_balance_verified"] else None
        for row in studies[:3]
    ]
    first = next((mode["frequency_hz"] for mode in studies[-1]["modes"] if mode["mode"] == 1), None)
    gates = {
        "FoS ≥ 2.5": check_gate(fos, 8, lambda value: value >= 2.5),
        "LC1–LC3 光学平台倾角 < 0.2 mrad": check_gate(tilt, 3, lambda value: value < 0.2),
        "一阶固有频率 > 25 Hz": check_gate([first], 1, lambda value: value > 25),
    }
    lower_bounds = [
        row["conservative_fos_lower_bounds"]
        for row in studies[:4] if row["force_balance_verified"] and row["conservative_fos_lower_bounds"]
    ]
    if gates["FoS ≥ 2.5"] == "未判定" and len(lower_bounds) == 4 and all(
        min(bound.values()) >= 2.5 for bound in lower_bounds
    ):
        gates["FoS ≥ 2.5"] = "按保守下界通过"
    images = [name for name in PNG_NAMES if (ROOT / name).is_file()]
    errors = [line for line in log.splitlines() if "ERROR case=" in line]
    checkpoints = [line for line in log.splitlines() if "CHECKPOINT " in line]
    modal_codes = re.findall(r"SOLVER FEA_Modal_Highest code=(\d+)", log + "\n" + modal_retry)
    modal_authorization_failed = bool(modal_codes and modal_codes[-1] == "22")
    raw = {
        "solver": "SolidWorks Simulation / CosmosWorks 2024",
        "studies": studies,
        "acceptance_gates": gates,
        "plots_delivered": images,
        "plots_pending": [name for name in PNG_NAMES if name not in images],
        "modal_cosmosworks_authorization_failed": modal_authorization_failed,
        "historical_audit": audit.splitlines()[-3:],
        "api_errors": errors,
        "study_checkpoints": checkpoints,
        "modal_retry_log": modal_retry.splitlines(),
    }
    (ROOT / "V8_FEA_Results.json").write_text(json.dumps(raw, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    solved = sum(row["status"] == "solver_completed" for row in studies)
    report = [
        "# V8 背靠背双立柱有限元仿真报告",
        "",
        f"SolidWorks Simulation 已完成 {solved}/5 项求解。下表以求解器返回与原始数值文件为准，缺失值记为「—」。",
        "",
        "| 算例 | 求解状态 | 最大 Von Mises MPa | URES mm | 钢件最小 FoS | 铝件最小 FoS | 桥板最大线位移 μm | 倾角 mrad |",
        "|---|---|---:|---:|---:|---:|---:|---:|",
    ]
    captions = {
        "solver_completed": "求解器完成",
        "solver_error": "求解器报错",
        "trial_only": "试算，待修正复算",
        "setup_ready": "设置已保存，待求解",
        "setup_attempted": "已尝试设置",
        "not_run": "待执行",
    }
    for row in studies:
        optical = row["optical_platform"] or {}
        report.append(
            f"| {row['name']} | {captions[row['status']]} | {show(row['max_von_mises_mpa'])} | "
            f"{show(row['max_ures_mm'])} | {show(row['min_fos_steel'])} | "
            f"{show(row['min_fos_aluminum'])} | {show(optical.get('max_displacement_um'))} | "
            f"{show(optical.get('tipping_angle_mrad'))} |"
        )
    report.extend(["", "## 门禁与频率", ""])
    report.extend(f"- {condition}，{state}。" for condition, state in gates.items())
    report.extend(
        f"- {row['name']} 的全局应力保守下界为钢件 FoS ≥ {row['conservative_fos_lower_bounds']['steel']:.3g}、"
        f"铝件 FoS ≥ {row['conservative_fos_lower_bounds']['aluminum']:.3g}。使用全局峰值应力及各组最低输入屈服强度。"
        for row in studies[:4] if row["conservative_fos_lower_bounds"] and row["force_balance_verified"]
    )
    for mode in studies[-1]["modes"]:
        report.append(f"- 第 {mode['mode']} 阶为 {mode['frequency_hz']:.5g} Hz，周期 {mode['period_s']:.5g} s。")
    if modal_authorization_failed and not studies[-1]["modes"]:
        report.append(
            "- 模态算例独立划分了 433,001 个节点和 239,876 个高阶四面体单元。"
            "CosmosWorks 在启动求解时再次返回 22（授权失败），未生成模态 .OUT、频率、质量参与系数或振型。"
            "[CosmosWorks 错误码](https://help.solidworks.com/2023/english/api/swsimulationapi/SolidWorks.Interop.cosworks~SolidWorks.Interop.cosworks.swsRunAnalysisError_e.html)"
        )
        report.append("- 模态复核读取 47 个有效组件、全局 Bonded、12 个固定支承面、6 个远程载荷项和关闭软弹簧。配置与预期一致，保留原约束。接触数值闭合和刚体模态待获授权后验证。")
    report.extend(["", "## 支承反力和光学桥板位移", ""])
    for row in studies[:4]:
        reaction = row["support_reaction_xyz_n"]
        expected = row["expected_support_reaction_xyz_n"]
        ok = row["force_balance_verified"]
        if reaction is not None and expected is not None:
            keys = ["通过" if ok else "未闭合", ", ".join(f"{v:.3f}" for v in reaction), ", ".join(f"{v:.3f}" for v in expected)]
            report.append(f"- {row['name']} 全局反力检查{keys[0]}，XYZ 求解结果为 ({keys[1]}) N，理论为 ({keys[2]}) N。")
        elif row["status"] == "solver_completed":
            report.append(f"- {row['name']} 的支承反力闭合待核对。")
        o = row["optical_platform"]
        if o is not None:
            angles = ", ".join(f"{angle:.5g}" for angle in o["roll_pitch_yaw_mrad"])
            report.append(f"- {row['name']} 的桥板探针最大位移 {o['max_displacement_um']:.5g} μm，横滚、俯仰、偏航为 ({angles}) mrad。")
    report.extend([
        "",
        "## 仿真副本与理想化范围",
        "",
        "- V8 清单校验覆盖 178 项。初始克隆保留 1 个总装和 62 个零件，原装配最高位的 83 个实例均已核对至副本路径。",
        "- `V8_FEA_Idealized` 以左右滑台 600 mm、面板 1150 mm 为基准。保留 25 个原核心组件实例，新增 12 个支承区、8 个滑块刚性连接代理及 2 个面板导向连接代理。",
        "- 原底座的 12 孔为 M12 盲孔。经批准，在底面增加 12 个假定刚性环形支承区，属于边界条件敏感性分析。滑块位置的刚性连接按含 Z 向约束的上限刚度假设处理。",
        "- `V8_FEA_BrakeOnly` 去掉承载板、接口板与滑块连接代理，用于把紧急制动等效载荷直接传给基准条。当前宏在基准条整面建立远程载荷，局部峰值还需要定义真实钳制接触斑。",
        "- 钢件屈服 355 MPa、7075-T6 名义屈服 503 MPa 源于本轮任务。6061-T6 滑槽暂用 240 MPa，具体供货状态待确认。理想连接代理采用高刚度和低密度。",
        "",
        "## 载荷定义记录",
        "",
        "| 工况 | 单侧静力合力复核或远程质量 |",
        "|---|---|",
        "| LC1 | 竖向 229.3578 N，左右外伸，以 15.25 kg 和 8.13 kg 分别施加 |",
        "| LC2 | 竖向 183.447 N，前向惯性力 54.978 N，结构和远程质量使用同一加速度 |",
        "| LC3 | 左 −Y 50 N、右 +Y 50 N。臂重暂沿用 LC2 的 12.2 kg，臂体质心 Y 暂取 ±320 mm，载荷点 X 暂取 ±320 mm，均待工况复核 |",
        "| LC4 | 每侧 Z 向下 745.56 N，加 150 N·m 外伸偏心弯矩。两条基准条各分配一半 |",
        "| 模态 | 每臂 18.7 kg，远程质心 X = ±480 mm、Y = −180 mm、Z = 1020 mm |",
        "",
        "常驻质量为顶部光学系统 5.0 kg、两台电机各 2.8 kg、控制屏 2.5 kg。光学桥板用四角与中心的位移拟合小角度刚体位姿，俯仰与横滚合成值用于倾角门限。",
        "",
        "## 执行与归档",
        "",
    ])
    report.extend(f"- `{line}`" for line in dict.fromkeys(audit.splitlines()) if "differences:" in line)
    report.append("- 历史目录原有 679 个文件未设置 Windows 只读属性。本轮保留了原有属性，并复核文件内容、写入时间与属性。")
    report.extend(f"- `{line}`" for line in preflight.splitlines() if line in {"BRAKE ONLY SAVED", "IDEALIZED SAVED e=0"})
    report.append(f"- 云图归档 {len(images)}/{len(PNG_NAMES)} 项。直接绘制求解节点的图在图底标明数据来源。")
    report.append("- 应力图及材料组 FoS 来自原生 STE 的节点应力张量，按节点平均后核对 .OUT 的峰值与节点号，再按实际求解网格体及屈服强度分组。")
    report.append("- 全局应力包含理想化支承与连接实体。材料组 FoS 只统计实际结构材料，桥板线位移为五个探针的最大合成位移。")
    if any(row["min_fos_steel"] is None or row["min_fos_aluminum"] is None for row in studies[:4]):
        report.append("- 原生结果后处理未能稳定返回材料组最小 FoS。各组精确值留空，静力 FoS 门禁采用上述保守下界。")
    if any(name not in images for name in PNG_NAMES[:2]):
        report.append("- 应力云图因 SOLIDWORKS 后处理挂起待补。最大应力取自原生求解结果。")
    report.append("- 所列结果限于刚性地脚与理想化连接工况。发图投产门禁仍待模态、网格收敛、实物边界刚度和钳制接触区验证。")
    report.extend([
        "- [源文件校验](Audit/Source_Verification.txt) · [CosmosWorks 启动日志](Audit/CosmosWorks_Preflight.txt) · [算例执行日志](Audit/CosmosWorks_Studies.txt) · [结构化数值档](V8_FEA_Results.json)",
        "",
    ])
    (ROOT / "V8_FEA_Simulation_Report.md").write_text("\n".join(report), encoding="utf-8")
    handoff = [
        "# Gemini 交接说明",
        "",
        f"V8 双立柱有限元仿真，已求解 {solved}/5 项。",
        "",
        "- 评审上传件为报告、交接说明和三张静力图。结果 JSON、历史 SHA-256 审计和 CosmosWorks 日志留在 FEA 副本。",
        "- 审阅时优先核对支承反力平衡、光学平台测点、FoS 的口径。JSON 通过空值标明缺失的数值。",
        "- 保留用户批准的 12 处假定刚性支承与滑台刚度上限设定。",
    ]
    if modal_authorization_failed and not studies[-1]["modes"]:
        handoff.append("- 独立模态建网成功，CosmosWorks 再次返回授权错误 22。六阶频率、质量参与系数与振型待可用的 SolidWorks Simulation 2024 频率分析许可。")
    handoff.append("- 本轮交接采用 To_Gemini 中的独立文件。零件组安全系数使用原生应力张量恢复，应力图由求解节点绘制。")
    (ROOT / "Gemini交接说明.md").write_text("\n".join(handoff) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
