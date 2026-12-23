#!/usr/bin/env python3
"""Draws the README figures from results/ into docs/figures/.

usage: python scripts/plot_results.py        (needs matplotlib)
"""
import csv
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import FuncFormatter, MaxNLocator

ROOT = Path(__file__).resolve().parent.parent
RESULTS, FIGURES = ROOT / "results", ROOT / "docs" / "figures"

COLOR = {"aux": "#f47230", "log": "#257de0"}
NAME = {"aux": "Auxiliary + main", "log": "Logarithmic merging"}
INK, MUTED, GRID, AXIS = "#191919", "#666666", "#e7e7e7", "#c2c2c2"

plt.rcParams.update({
    "font.family": "sans-serif",
    "font.sans-serif": ["Segoe UI", "Helvetica Neue", "Arial", "DejaVu Sans"],
    "font.size": 11, "text.color": INK, "axes.labelcolor": MUTED,
    "xtick.color": MUTED, "ytick.color": MUTED, "axes.edgecolor": AXIS,
    "axes.spines.top": False, "axes.spines.right": False, "axes.spines.left": False,
    "axes.axisbelow": True, "axes.grid": True, "axes.grid.axis": "y",
    "grid.color": GRID, "grid.linewidth": 1, "ytick.left": False,
    "legend.frameon": False,
})
millions = FuncFormatter(lambda v, _: f"{v / 1e6:g}M" if v else "0")


def rows(path):
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def trace(mode, n):
    data = rows(RESULTS / "traces" / f"trace_{mode}_{n}.csv")
    return {k: [int(r[k]) for r in data] for k in data[0]}


def new_figure(title, xlabel, ylabel, pad=32):
    fig, ax = plt.subplots(figsize=(8, 4.4), dpi=160)
    ax.set_title(title, loc="left", fontsize=13, fontweight="semibold", pad=pad)
    ax.set_xlabel(xlabel)
    ax.set_ylabel(ylabel)
    return fig, ax


def save(fig, name):
    fig.tight_layout()
    fig.savefig(FIGURES / name, facecolor="white")
    plt.close(fig)
    print("wrote", FIGURES / name)


def total_cost():
    data = {(r["mode"], int(r["n"])): int(r["postings_written"]) for r in rows(RESULTS / "dynamic.csv")}
    sizes = sorted({n for _, n in data})
    fig, ax = new_figure("Total write cost by auxiliary index size",
                         "Auxiliary index size n (postings)", "Postings written")
    width = 0.2
    for mode, shift in (("aux", -0.11), ("log", 0.11)):
        values = [data[mode, n] for n in sizes]
        bars = ax.bar([i + shift for i in range(len(sizes))], values, width, color=COLOR[mode], label=NAME[mode])
        ax.bar_label(bars, [f"{v / 1e6:.0f}M" for v in values], padding=3, color=INK, fontsize=10)
    ax.set_xticks(range(len(sizes)), [f"{n:,}" for n in sizes])
    ax.tick_params(axis="x", length=0)
    ax.yaxis.set_major_formatter(millions)
    ax.legend(loc="lower left", bbox_to_anchor=(-0.01, 1.0), ncols=2)
    save(fig, "total-write-cost.png")


def cumulative_cost(n=100000):
    fig, ax = new_figure(f"Cumulative write cost as the collection grows (n = {n:,})",
                         "Postings indexed so far", "Postings written")
    for mode in ("aux", "log"):
        t = trace(mode, n)
        x, y = t["postings_so_far"], t["postings_written"]
        ax.plot(x, y, color=COLOR[mode], linewidth=2, label=NAME[mode], solid_capstyle="round")
        ax.plot(x[-1], y[-1], "o", color=COLOR[mode], markersize=8, markeredgecolor="white", markeredgewidth=2)
        ax.annotate(f"{y[-1] / 1e6:.0f}M", (x[-1], y[-1]), xytext=(8, 0),
                    textcoords="offset points", va="center", color=INK)
    ax.set_xlim(0, 6.1e6)
    ax.set_ylim(0)
    ax.xaxis.set_major_formatter(millions)
    ax.yaxis.set_major_formatter(millions)
    ax.legend(loc="lower left", bbox_to_anchor=(-0.01, 1.0), ncols=2)
    save(fig, "cumulative-write-cost.png")


def disk_indexes(n=100000):
    t = trace("log", n)
    fig, ax = new_figure(f"On-disk indexes a query must read, logarithmic merging (n = {n:,})",
                         "Postings indexed so far", "Indexes on disk", pad=12)
    ax.step(t["postings_so_far"], t["disk_indexes"], where="post", color=COLOR["log"], linewidth=2)
    ax.set_xlim(0, 6.1e6)
    ax.set_ylim(0, max(t["disk_indexes"]) + 0.5)
    ax.xaxis.set_major_formatter(millions)
    ax.yaxis.set_major_locator(MaxNLocator(integer=True))
    save(fig, "disk-indexes.png")


if __name__ == "__main__":
    FIGURES.mkdir(parents=True, exist_ok=True)
    total_cost()
    cumulative_cost()
    disk_indexes()
