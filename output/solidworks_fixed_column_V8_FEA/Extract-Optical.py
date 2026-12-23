"""Read five bridge probes from the native Solver GEN and LCD streams.

This decoder applies to the checked SolidWorks Simulation 2024 solver files.
The solver listing is checked independently before a probe is accepted.
"""

import json
import re
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent
CASES = ("FEA_LC1_Side_Reach", "FEA_LC2_Front_Reach", "FEA_LC3_Asym_Twist", "FEA_LC4_Brake_Shock")
TARGETS = np.array([[-170, -90, 1340], [170, -90, 1340], [-170, 90, 1340], [170, 90, 1340], [0, 0, 1340]])
COORDINATE = np.dtype({"names": ["xyz"], "formats": [("<f4", 3)], "offsets": [0], "itemsize": 52})
TRANSLATION = np.dtype({
    "names": ["node", "xyz"],
    "formats": ["<i4", ("<f8", 3)],
    "offsets": [0, 4],
    "itemsize": 80,
})


def extract(folder):
    marker = "completed_corrected.txt" if folder.name == CASES[3] else "gravity_corrected.txt"
    if not (folder / marker).is_file():
        return
    for location in (folder / "Recovery", folder / "recovery_input", folder):
        listing = next(location.glob("*.OUT"), None)
        file_gen = next(location.glob("*.GEN"), None)
        file_lcd = next(location.glob("*.LCD"), None)
        if listing and file_gen and file_lcd:
            break
    else:
        return
    native = listing.read_text(encoding="utf-8", errors="replace")
    expected = re.search(r"MAXIMUM RESULTANT DISPLACEMENT\s+NODE\s+(\d+)\s+MAX\.\s+([\d.Ee+-]+)", native)
    limits = re.search(r"MINIMUM/MAXIMUM DISPLACEMENTS.*?MIN\.\s+([.\dEe+-]+)\s+([.\dEe+-]+)\s+([.\dEe+-]+)", native, re.S)
    if not (expected and limits and "T O T A L   S O L U T I O N" in native):
        return
    node_count = int(np.fromfile(file_lcd, dtype="<i4", count=4)[3])
    if node_count <= 0 or file_lcd.stat().st_size != 80 * (11 + node_count):
        raise ValueError(f"{folder.name} LCD record size")
    data = np.memmap(file_lcd, mode="r", dtype=TRANSLATION, offset=880, shape=(node_count,))
    if not np.array_equal(data["node"], np.arange(1, node_count + 1)):
        raise ValueError(f"{folder.name} LCD node sequence")
    points = np.memmap(file_gen, mode="r", dtype=COORDINATE, offset=1032, shape=(node_count,))["xyz"]
    if not np.isfinite(points).all() or not np.isfinite(data["xyz"]).all():
        raise ValueError(f"{folder.name} records contain invalid values")
    norms = np.linalg.norm(data["xyz"], axis=1)
    maximum = int(norms.argmax())
    if maximum + 1 != int(expected.group(1)) or not np.isclose(norms[maximum], float(expected.group(2)), rtol=1e-5, atol=1e-12):
        raise ValueError(f"{folder.name} decoded URES disagrees with .OUT")
    if not np.allclose(data["xyz"].min(axis=0), list(map(float, limits.groups())), rtol=1e-5, atol=1e-12):
        raise ValueError(f"{folder.name} decoded component minima disagree with .OUT")
    records = {}
    indexes = []
    for i, target in enumerate(TARGETS):
        distance = np.linalg.norm(points * 1000 - target, axis=1)
        j = int(distance.argmin())
        if distance[j] > 0.02:
            raise ValueError(f"{folder.name} bridge node too far from {target} mm")
        indexes.append(j)
        records[f"optical_node_{i}"] = [j + 1, *(float(v) for v in points[j] * 1000)]
    for i in range(3):
        records[f"optical_mm_component_{i}"] = [float(v) for v in data["xyz"][indexes, i] * 1000]
    output = {
        "method": "SolidWorks Simulation 2024 native GEN coordinates + LCD translations; verified against OUT extrema",
        "max_ures_node": maximum + 1,
        "records": records,
    }
    (folder / "optical_nodes.json").write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")
    print(f"{folder.name}: bridge nodes {', '.join(str(j + 1) for j in indexes)}")
    names = {
        CASES[1]: "FEA_LC2_Displacement",
        CASES[2]: "FEA_LC3_Twist_Displacement",
    }
    if folder.name in names:
        plot_nodes(folder.name, names[folder.name], points, norms)


def plot_nodes(case, name, points, displacement):
    path = ROOT / f"{name}.png"
    if (ROOT / "Results" / f"{name}.bmp").is_file():
        return
    import matplotlib
    matplotlib.use("Agg")
    from matplotlib import pyplot as plt

    fig = plt.figure(figsize=(10, 9))
    fig.subplots_adjust(left=0.07, right=0.9, bottom=0.14, top=0.89)
    ax = fig.add_subplot(projection="3d", proj_type="ortho")
    xyz = points * 1000
    cloud = ax.scatter(*xyz.T, c=displacement * 1000, s=0.25, cmap="viridis", depthshade=False, linewidths=0)
    ax.view_init(elev=19, azim=-55)
    ax.set_box_aspect(np.ptp(xyz, axis=0))
    ax.set(xlabel="X (mm)", ylabel="Y (mm)", zlabel="Z (mm)")
    ax.set_xticks([-200, 0, 200])
    ax.set_yticks([-150, 0, 150])
    fig.suptitle(f"{case}  |  Resultant displacement", y=0.95, fontsize=15)
    colorbar = fig.colorbar(cloud, ax=ax, shrink=0.7, pad=0.07)
    colorbar.set_label("URES (mm)")
    fig.text(0.5, 0.042, "SolidWorks Simulation 2024 solver node data  •  undeformed coordinates", ha="center")
    fig.savefig(path, dpi=195, facecolor="white")
    plt.close(fig)


if __name__ == "__main__":
    for case in CASES:
        extract(ROOT / "Results" / case)
