"""Recover averaged nodal stress and structural material FoS from native solver data."""

import json
import re
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

ROOT = Path(__file__).resolve().parent
FOUR_CASES = sorted((ROOT / "Results").glob("FEA_LC[1-4]_*"))
MAXIMUM = re.compile(
    r"MAXIMUM NODAL VON MISES STRESS[^\n]*\s+\*+\s+NODE\s+(\d+)\s+MAX\.\s+([.\dEe+-]+)"
)


def data_dir(folder):
    for candidate in (folder / "Recovery", folder / "recovery_input", folder):
        if all(next(candidate.glob(f"*.{ext}"), None) for ext in ("STE", "GEN", "OUT")):
            return candidate
    return None


def stress_fields(folder):
    source = data_dir(folder)
    if source is None:
        return
    listing = next(source.glob("*.OUT")).read_text(encoding="utf-8", errors="replace")
    peak = MAXIMUM.search(listing)
    if peak is None:
        return
    contents = np.memmap(next(source.glob("*.STE")), mode="r", dtype="<f4")
    words = contents.view("<i4")
    heads = np.flatnonzero((contents[:-3] == 189) & (contents[1:-2] == 92) & (contents[2:-1] == 10)) - 1
    element_count = int(words[16])
    if len(heads) != element_count or not np.array_equal(words[heads], np.arange(1, element_count + 1)):
        raise ValueError(f"{folder.name}: invalid stress element headers")
    if not np.all(np.diff(heads) == 189):
        raise ValueError(f"{folder.name}: unexpected stress element record size")
    records = heads[:, None] + 29 + 8 * np.arange(10)
    nodes = words[records]
    node_count = int(nodes.max())
    if nodes.min() != 1:
        raise ValueError(f"{folder.name}: unexpected first stress node")
    counts = np.bincount(nodes.ravel(), minlength=node_count + 1)[1:]
    if not counts.all():
        raise ValueError(f"{folder.name}: missing nodal tensor")
    sx, sy, sz, txy, tyz, tzx = [
        np.bincount(nodes.ravel(), weights=contents[records + j].ravel(), minlength=node_count + 1)[1:] / counts
        for j in range(1, 7)
    ]
    stress = np.sqrt(((sx - sy)**2 + (sy - sz)**2 + (sz - sx)**2) / 2 + 3 * (txy**2 + tyz**2 + tzx**2))
    kmax = int(stress.argmax())
    if kmax + 1 != int(peak.group(1)) or not np.isclose(stress[kmax], float(peak.group(2)), rtol=5e-5):
        raise ValueError(f"{folder.name}: recovered Von Mises peak disagrees with native listing")
    nodes_in_gen = np.memmap(next(source.glob("*.GEN")), mode="r", dtype="<i4", offset=1032, shape=(node_count, 13))
    xyz_mm = nodes_in_gen[:, :3].copy().view("<f4") * 1000
    initial_groups = nodes_in_gen[:, 10] >> 16
    n_groups, groups = connected_components(
        coo_matrix(
            (np.ones(nodes.size - element_count, dtype=np.int8),
             (np.repeat(nodes[:, 0] - 1, 9), nodes[:, 1:].ravel() - 1)),
            shape=(node_count, node_count),
        ).tocsr(),
        directed=False,
    )
    brake = "LC4" in folder.name
    if n_groups != (35 if brake else 47):
        raise ValueError(f"{folder.name}: unexpected number of mesh bodies {n_groups}")
    votes = np.zeros((n_groups, n_groups + 1), dtype=np.int64)
    valid = (initial_groups > 0) & (initial_groups <= n_groups)
    np.add.at(votes, (groups[valid], initial_groups[valid]), 1)
    group_ids = votes.argmax(axis=1)
    if len(np.unique(group_ids)) != n_groups or np.min(votes.max(axis=1) / np.bincount(groups)) < 0.95:
        raise ValueError(f"{folder.name}: body membership did not validate")
    body = group_ids[groups]
    node_file = next(source.glob("*.NOD"), None)
    if node_file is not None:
        with node_file.open("rb") as f:
            f.seek(-node_count * 128, 2)
            nd = np.fromfile(f, dtype="<i4", count=node_count * 32).reshape(-1, 32)
        if not np.array_equal(nd[:, 0], np.arange(1, node_count + 1)) or not np.array_equal(nd[:, 13], body):
            raise ValueError(f"{folder.name}: recovered body ownership disagrees with NOD references")
    narrow_rail = {16, 17} if brake else {7, 11}
    other_aluminum = {22} if brake else {1, 21, 22, 24, 25}
    structure = set(range(1, 23 if brake else 26)) - ({21} if brake else set())
    details = []
    for k in sorted(structure):
        assigned = np.flatnonzero(body == k)
        top = int(assigned[np.argmax(stress[assigned])])
        yield_mpa = 240 if k in narrow_rail else 503 if k in other_aluminum else 355
        mpa = float(stress[top] / 1e6)
        details.append({"mesh_body": k, "peak_node": top + 1, "peak_von_mises_mpa": mpa,
                        "yield_mpa": yield_mpa, "minimum_fos": yield_mpa / mpa})
    output = {
        "method": "Native STE averaged nodal stress tensor, checked against solver OUT peak; GEN body IDs checked by element connectivity",
        "source_folder": source.relative_to(ROOT).as_posix(),
        "maximum_node": kmax + 1,
        "maximum_von_mises_mpa": float(stress[kmax] / 1e6),
        "minimum_fos_steel": min(x["minimum_fos"] for x in details if x["yield_mpa"] == 355),
        "minimum_fos_aluminum": min(x["minimum_fos"] for x in details if x["yield_mpa"] != 355),
        "mesh_bodies": details,
    }
    (folder / "material_fos.json").write_text(json.dumps(output, indent=2) + "\n", encoding="utf-8")
    if "LC1" in folder.name or "LC2" in folder.name:
        plot_stress(folder.name, xyz_mm, stress / 1e6, kmax)
    print(folder.name, output["minimum_fos_steel"], output["minimum_fos_aluminum"])


def plot_stress(case, xyz, mpa, peak):
    import matplotlib
    matplotlib.use("Agg")
    from matplotlib import pyplot as plt
    from matplotlib.colors import PowerNorm

    fig = plt.figure(figsize=(10, 9))
    fig.subplots_adjust(left=0.07, right=0.9, bottom=0.14, top=0.89)
    ax = fig.add_subplot(projection="3d", proj_type="ortho")
    cloud = ax.scatter(*xyz.T, c=mpa, s=0.3, cmap="inferno", norm=PowerNorm(0.38, vmin=0, vmax=mpa[peak]),
                       depthshade=False, linewidths=0)
    ax.scatter(*xyz[peak], color="#03bed6", s=25, depthshade=False, marker="x")
    ax.view_init(elev=19, azim=-55)
    ax.set_box_aspect(np.ptp(xyz, axis=0))
    ax.set(xlabel="X (mm)", ylabel="Y (mm)", zlabel="Z (mm)")
    ax.set_xticks([-200, 0, 200])
    ax.set_yticks([-150, 0, 150])
    fig.suptitle(f"{case}  |  Nodal Von Mises stress", y=0.95, fontsize=15)
    colorbar = fig.colorbar(cloud, ax=ax, shrink=0.7, pad=0.07)
    colorbar.set_label("Von Mises stress (MPa)")
    fig.text(0.5, 0.065, f"Global peak {mpa[peak]:.3f} MPa at node {peak + 1} (cyan ×)", ha="center")
    fig.text(0.5, 0.035, "SolidWorks Simulation 2024 solver data  •  averaged nodal tensor", ha="center")
    fig.savefig(ROOT / f"{case.rsplit('_', 2)[0]}_Stress.png", dpi=195, facecolor="white")
    plt.close(fig)


if __name__ == "__main__":
    for case_dir in FOUR_CASES:
        stress_fields(case_dir)
