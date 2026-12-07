"""
compare.py - Compares A* with simpler ways of ordering a rescue run.

Methods
  A*                          optimal order (rescue_planner.a_star)
  Nearest neighbor            always go to the closest report next
  Urgent first, then nearest  all Urgent, then Needs Help, then Sighted
  Oldest report first         first come, first served

Data
  1. The 4 open demo reports from supabase/scripts/seed_demo.sql.
  2. Simulated runs: random reports around Batangas City (4 to 10 stops,
     200 runs per size, fixed random seed so results can be repeated).
     Simulated data is used because the demo seed has only 4 open reports
     and real user reports are private (see PRIVACY.md).

Output (in ai/results/)
  runs.csv        one row per run and method
  summary.md      tables used in the presentation
  figures/*.png   charts

Run:  python ai/compare.py
Uses pandas, numpy and matplotlib (same as data_science/).
"""

import random
import sys
from datetime import datetime, timedelta
from pathlib import Path

import matplotlib
matplotlib.use("Agg")  # charts to files only
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import rescue_planner as rp  # noqa: E402
from test_planner import DEMO, START  # noqa: E402  (shared demo case)

OUT = HERE / "results"
FIG = OUT / "figures"
FIG.mkdir(parents=True, exist_ok=True)

SEED = 413
SIZES = range(4, rp.MAX_STOPS + 1)
RUNS_PER_SIZE = 200
CENTER = (13.7565, 121.0583)  # Batangas City proper
URGENCY_MIX = {"urgent": 0.3, "needs_help": 0.4, "sighted": 0.3}
NOW = datetime(2026, 12, 6, 12, 0)

METHOD_ORDER = list(rp.ALL_METHODS)
COLORS = {  # A* highlighted, the rest muted (same idea as data_science/)
    "A*": "#C4531F",
    "Nearest neighbor": "#8A746C",
    "Urgent first, then nearest": "#B5A198",
    "Oldest report first": "#D9CBC3",
}

plt.rcParams.update({
    "font.size": 10,
    "axes.spines.top": False,
    "axes.spines.right": False,
    "axes.grid": True,
    "axes.axisbelow": True,
    "grid.color": "#e6e6e6",
    "axes.titleweight": "bold",
})


# ----------------------------------------------------------------- data

def random_point(rng: random.Random, center, max_km):
    """Uniform random point inside a circle of max_km around center."""
    r = max_km * (rng.random() ** 0.5)
    angle = rng.uniform(0, 2 * np.pi)
    dlat = (r * np.cos(angle)) / 111.32
    dlng = (r * np.sin(angle)) / (111.32 * np.cos(np.radians(center[0])))
    return center[0] + dlat, center[1] + dlng


def random_run(rng: random.Random, n: int):
    start = random_point(rng, CENTER, 3)
    stops = []
    for i in range(n):
        lat, lng = random_point(rng, CENTER, 6)
        urgency = rng.choices(list(URGENCY_MIX), weights=list(URGENCY_MIX.values()))[0]
        created = NOW - timedelta(minutes=rng.randint(10, 48 * 60))
        stops.append(rp.Stop(f"r{i}", lat, lng, urgency, created))
    return start, stops


# ----------------------------------------------------------------- metrics

def row_for(plan: rp.Plan, stops, run_id, n, best_cost):
    urgent_km = [km for i, km in zip(plan.order, plan.arrival_km) if stops[i].urgency == "urgent"]
    urgent_pos = [k + 1 for k, i in enumerate(plan.order) if stops[i].urgency == "urgent"]
    return {
        "run": run_id,
        "stops": n,
        "method": plan.method,
        "weighted_wait": plan.cost,
        "extra_wait_pct": 100 * (plan.cost - best_cost) / best_cost if best_cost else 0.0,
        "optimal": abs(plan.cost - best_cost) < 1e-9,
        "total_km": plan.total_km,
        "urgent_avg_km": np.mean(urgent_km) if urgent_km else np.nan,
        "urgent_avg_position": np.mean(urgent_pos) if urgent_pos else np.nan,
        "nodes_expanded": plan.nodes_expanded,
        "ms": plan.seconds * 1000,
    }


def run_experiment():
    rng = random.Random(SEED)
    rows, search_rows = [], []
    run_id = 0
    for n in SIZES:
        for _ in range(RUNS_PER_SIZE):
            start, stops = random_run(rng, n)
            best = rp.a_star(start, stops)
            ucs = rp.a_star(start, stops, use_heuristic=False)
            assert abs(best.cost - ucs.cost) < 1e-9
            for name in METHOD_ORDER:
                plan = best if name == "A*" else rp.ALL_METHODS[name](start, stops)
                rows.append(row_for(plan, stops, run_id, n, best.cost))
            search_rows.append({"run": run_id, "stops": n,
                                "astar_nodes": best.nodes_expanded, "ucs_nodes": ucs.nodes_expanded,
                                "astar_ms": best.seconds * 1000, "ucs_ms": ucs.seconds * 1000,
                                "all_states": n * 2 ** (n - 1) + 1})
            run_id += 1
    return pd.DataFrame(rows), pd.DataFrame(search_rows)


# ----------------------------------------------------------------- charts

def chart_extra_wait(df):
    data = df.groupby("method")["extra_wait_pct"].mean().reindex(METHOD_ORDER)
    fig, ax = plt.subplots(figsize=(7, 3.6))
    bars = ax.barh(data.index[::-1], data.values[::-1], color=[COLORS[m] for m in data.index[::-1]])
    for b, v in zip(bars, data.values[::-1]):
        ax.text(v + 0.5, b.get_y() + b.get_height() / 2, f"+{v:.1f}%", va="center")
    ax.set_xlabel("Extra weighted waiting compared with A* (%)")
    ax.set_title("How much longer animals wait with each method")
    ax.grid(axis="y", visible=False)
    ax.set_xlim(0, data.max() * 1.2 + 1)
    fig.text(0.01, 0.01, f"{df['run'].nunique()} simulated runs, 4-10 reports each", fontsize=8, color="#666")
    fig.tight_layout(rect=(0, 0.03, 1, 1))
    fig.savefig(FIG / "extra_wait_by_method.png", dpi=160)
    plt.close(fig)


def chart_urgent_km(df):
    data = df.groupby("method")["urgent_avg_km"].mean().reindex(METHOD_ORDER)
    km = df.groupby("method")["total_km"].mean().reindex(METHOD_ORDER)
    x = np.arange(len(METHOD_ORDER))
    fig, ax = plt.subplots(figsize=(7.5, 3.8))
    ax.bar(x - 0.2, data.values, 0.4, color=[COLORS[m] for m in METHOD_ORDER], label="Before reaching an Urgent animal")
    ax.bar(x + 0.2, km.values, 0.4, color=[COLORS[m] for m in METHOD_ORDER], alpha=0.4,
           label="Whole route")
    for i in range(len(x)):
        ax.text(x[i] - 0.2, data.values[i] + 0.2, f"{data.values[i]:.1f}", ha="center", fontsize=9)
        ax.text(x[i] + 0.2, km.values[i] + 0.2, f"{km.values[i]:.1f}", ha="center", fontsize=9)
    ax.set_xticks(x, [m.replace(", then", ",\nthen") for m in METHOD_ORDER])
    ax.set_ylabel("Average km")
    ax.set_title("Km travelled: to Urgent animals and in total")
    ax.legend(frameon=False, loc="upper left")
    ax.grid(axis="x", visible=False)
    fig.tight_layout()
    fig.savefig(FIG / "km_by_method.png", dpi=160)
    plt.close(fig)


def chart_search_effort(search):
    g = search.groupby("stops")[["astar_nodes", "ucs_nodes", "all_states"]].mean()
    fig, ax = plt.subplots(figsize=(7, 3.8))
    ax.plot(g.index, g["all_states"], "--", color="#B5A198", label="All possible states")
    ax.plot(g.index, g["ucs_nodes"], "o-", color="#8A746C", label="Uniform cost search (no heuristic)")
    ax.plot(g.index, g["astar_nodes"], "o-", color="#C4531F", label="A* (with heuristic)")
    ax.set_yscale("log")
    ax.set_xlabel("Reports in the run")
    ax.set_ylabel("States expanded (log scale)")
    ax.set_title("The heuristic cuts the search")
    ax.legend(frameon=False)
    fig.tight_layout()
    fig.savefig(FIG / "search_effort.png", dpi=160)
    plt.close(fig)


def chart_example_route():
    """One simulated run with 7 reports: A* vs nearest neighbor on a map."""
    rng = random.Random(SEED + 7)
    # pick a run where the two methods disagree, so the picture shows why
    while True:
        start, stops = random_run(rng, 7)
        a = rp.a_star(start, stops)
        nn = rp.nearest_neighbor(start, stops)
        if nn.cost > a.cost * 1.15:
            break
    marker = {"urgent": ("#E04F4F", "Urgent"), "needs_help": ("#E0902E", "Needs Help"),
              "sighted": ("#2BA59A", "Sighted")}
    fig, axes = plt.subplots(1, 2, figsize=(9, 4.4), sharex=True, sharey=True)
    for ax, plan in zip(axes, [nn, a]):
        pts = [start] + [(stops[i].lat, stops[i].lng) for i in plan.order]
        ax.plot([p[1] for p in pts], [p[0] for p in pts], "-", color="#8A746C", lw=1.5, zorder=1)
        ax.scatter([start[1]], [start[0]], marker="s", s=80, color="#3D2C29", zorder=3, label="Rescuer")
        for k, i in enumerate(plan.order, start=1):
            c, _ = marker[stops[i].urgency]
            ax.scatter([stops[i].lng], [stops[i].lat], s=170, color=c, zorder=2)
            ax.text(stops[i].lng, stops[i].lat, str(k), ha="center", va="center", color="white",
                    fontsize=8, fontweight="bold", zorder=4)
        ax.set_title(f"{plan.method}\nweighted wait {plan.cost:.0f}, route {plan.total_km:.1f} km", fontsize=10)
        ax.set_xticks([]); ax.set_yticks([]); ax.grid(False)
        for side in ax.spines.values():
            side.set_visible(False)
        ax.set_aspect(1 / np.cos(np.radians(CENTER[0])))
    handles = [plt.Line2D([], [], marker="o", ls="", color=c, markersize=9, label=l) for c, l in marker.values()]
    handles.append(plt.Line2D([], [], marker="s", ls="", color="#3D2C29", markersize=8, label="Rescuer start"))
    fig.legend(handles=handles, loc="lower center", ncol=4, frameon=False)
    fig.suptitle("Same 7 reports, two visiting orders (numbers = visit order)", fontweight="bold")
    fig.tight_layout(rect=(0, 0.07, 1, 1))
    fig.savefig(FIG / "example_route.png", dpi=160)
    plt.close(fig)


# ----------------------------------------------------------------- summary

def demo_table():
    rows = []
    for name in METHOD_ORDER:
        p = rp.ALL_METHODS[name](START, DEMO)
        rows.append({"Method": name,
                     "Order": " → ".join(DEMO[i].id for i in p.order),
                     "Weighted wait": round(p.cost, 1),
                     "Route km": round(p.total_km, 1)})
    return pd.DataFrame(rows)


def to_md(df: pd.DataFrame) -> str:
    cols = list(df.columns)
    lines = ["| " + " | ".join(cols) + " |", "|" + "---|" * len(cols)]
    cells = df.astype(str)  # column by column, so int columns stay int
    for row in cells.itertuples(index=False):
        lines.append("| " + " | ".join(row) + " |")
    return "\n".join(lines)


def write_summary(df, search):
    overall = df.groupby("method").agg(
        extra_wait=("extra_wait_pct", "mean"),
        optimal=("optimal", "mean"),
        route_km=("total_km", "mean"),
        urgent_km=("urgent_avg_km", "mean"),
        urgent_pos=("urgent_avg_position", "mean"),
    ).reindex(METHOD_ORDER)
    t1 = pd.DataFrame({
        "Method": overall.index,
        "Extra waiting vs A*": [f"+{v:.1f}%" for v in overall["extra_wait"]],
        "Runs where it found the best order": [f"{v * 100:.0f}%" for v in overall["optimal"]],
        "Avg route (km)": overall["route_km"].round(2),
        "Avg km before reaching an Urgent animal": overall["urgent_km"].round(2),
        "Avg visit position of Urgent animals": overall["urgent_pos"].round(2),
    })

    by_size = df.pivot_table(index="stops", columns="method", values="extra_wait_pct", aggfunc="mean")
    by_size = by_size[METHOD_ORDER[1:]].round(1).reset_index()
    by_size["stops"] = by_size["stops"].astype(int)
    by_size.columns = ["Reports"] + [f"{c} (+% wait)" for c in by_size.columns[1:]]

    s = search.groupby("stops").agg(astar=("astar_nodes", "mean"), ucs=("ucs_nodes", "mean"),
                                    states=("all_states", "first"), ms=("astar_ms", "mean"),
                                    ms_max=("astar_ms", "max")).reset_index()
    t3 = pd.DataFrame({
        "Reports": s["stops"],
        "All states": s["states"],
        "Uniform cost expands": s["ucs"].round(0).astype(int),
        "A* expands": s["astar"].round(0).astype(int),
        "Saved by heuristic": [f"{(1 - a / u) * 100:.0f}%" for a, u in zip(s["astar"], s["ucs"])],
        "A* time, avg / max (ms, Python)": [f"{a:.1f} / {m:.1f}" for a, m in zip(s["ms"], s["ms_max"])],
    })

    text = f"""# Rescue Run Planner: results

Generated by `python ai/compare.py` (random seed {SEED}). Do not edit by hand.

**Cost being minimised (weighted waiting):** for every report, km travelled before reaching it
× its urgency weight (Urgent 3, Needs Help 2, Sighted 1). Lower is better.

## 1. Demo data (open reports in `seed_demo.sql`, rescuer at BatStateU Alangilan)

{to_md(demo_table())}

## 2. Simulated runs ({df['run'].nunique()} runs, 4–10 reports each, around Batangas City)

{to_md(t1)}

### Extra waiting compared with A*, by number of reports

{to_md(by_size)}

## 3. Search effort: A* vs uniform cost search (both always optimal)

{to_md(t3)}

## Limits

- Distances are straight lines, not roads, so km are lower than real driving distance.
- One rescuer, one trip, no time windows or vehicle capacity.
- At most {rp.MAX_STOPS} reports per run, because the number of states grows as n × 2ⁿ.
"""
    (OUT / "summary.md").write_text(text, encoding="utf-8")
    return text


def main():
    df, search = run_experiment()
    df.to_csv(OUT / "runs.csv", index=False, float_format="%.4f")
    search.to_csv(OUT / "search_effort.csv", index=False, float_format="%.4f")
    chart_extra_wait(df)
    chart_urgent_km(df)
    chart_search_effort(search)
    chart_example_route()
    print(write_summary(df, search))


if __name__ == "__main__":
    main()
