#!/usr/bin/env python3
"""Render signals from a VCD file (as written by `ghdl -r ... --vcd=`) to a PNG.

    python3 tools/vcd2png.py build/counter_tb.vcd out.png \
        --signals h,cet,up_down,s,carry --start 0 --end 1700 --unit ns

Only the standard library and matplotlib are needed. Signal names match the
end of the VCD path, case-insensitively ("mli", or "c7.tick" to pick an instance). Vectors are shown as buses with
their unsigned decimal value. Prefix a vector with "~" to draw it as an analog
staircase instead, and join vectors with "+" to overlay them on one row
(e.g. "~modulants+refrn" draws a PWM carrier and its reference). Nothing is synthesised: every edge drawn comes
from the VCD.
"""
import argparse
import re
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402

UNIT = {"fs": 1e-15, "ps": 1e-12, "ns": 1e-9, "us": 1e-6, "ms": 1e-3, "s": 1.0}

# Brand: "Ink & Iris" (guilyx/branding)
BG, RAISED, LINE, HEAD, BODY, MUTED, ACCENT = (
    "#0d0e12", "#15171d", "#252833", "#e4e6ec", "#a5aab8", "#7c8291", "#8b95f0")


def parse_vcd(path):
    timescale = 1e-9
    vars_ = {}      # id -> (name, width)
    changes = {}    # id -> [(t, value_str)]
    scope = []
    t = 0
    with open(path) as f:
        text = f.read()
    tokens = iter(text.split())
    for tok in tokens:
        if tok == "$timescale":
            spec = []
            for x in tokens:
                if x == "$end":
                    break
                spec.append(x)
            m = re.match(r"(\d+)\s*([a-z]+)", "".join(spec))
            timescale = int(m.group(1)) * UNIT[m.group(2)]
        elif tok == "$scope":
            next(tokens)
            scope.append(next(tokens))
            next(tokens)
        elif tok == "$upscope":
            scope.pop()
            next(tokens)
        elif tok == "$var":
            _kind, width, ident, name = next(tokens), int(next(tokens)), next(tokens), next(tokens)
            for x in tokens:
                if x == "$end":
                    break
            vars_[ident] = (".".join(scope + [name]), width)
            changes.setdefault(ident, [])
        elif tok.startswith("#"):
            t = int(tok[1:])
        elif tok[0] in "bB":
            ident = next(tokens)
            changes[ident].append((t, tok[1:]))
        elif tok[0] in "01xXzZuU-wWlLhH" and len(tok) > 1 and tok[1:] in vars_:
            changes[tok[1:]].append((t, tok[0]))
    return timescale, vars_, changes


def find(vars_, wanted):
    def base(n):
        return re.sub(r"\[.*\]$", "", n.lower())
    hits = [i for i, (n, _) in vars_.items()
            if base(n) == wanted.lower() or base(n).endswith("." + wanted.lower())]
    if not hits:
        sys.exit(f"signal {wanted!r} not in VCD; have: {sorted(n for n, _ in vars_.values())}")
    # Prefer the shallowest (testbench-level) signal.
    return min(hits, key=lambda i: vars_[i][0].count("."))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("vcd")
    ap.add_argument("png")
    ap.add_argument("--signals", required=True, help="comma-separated names")
    ap.add_argument("--labels", help="comma-separated display labels")
    ap.add_argument("--start", type=float, default=0)
    ap.add_argument("--end", type=float)
    ap.add_argument("--unit", default="ns")
    ap.add_argument("--title", default="")
    ap.add_argument("--width", type=float, default=12)
    a = ap.parse_args()

    ts, vars_, changes = parse_vcd(a.vcd)
    scale = ts / UNIT[a.unit]
    specs = a.signals.split(",")
    labels = a.labels.split(",") if a.labels else specs
    rows = []  # (analog, [ids])
    for spec in specs:
        analog = spec.startswith("~") or "+" in spec
        rows.append((analog, [find(vars_, n) for n in spec.lstrip("~").split("+")]))
    ids = [r[1][0] for r in rows]
    last = max((c[-1][0] for c in changes.values() if c), default=0) * scale
    end = a.end if a.end is not None else last

    nrows = sum(2.0 if r[0] else 1.0 for r in rows)
    fig, ax = plt.subplots(figsize=(a.width, 0.62 * nrows + 1.0), dpi=150)
    fig.patch.set_facecolor(BG)
    ax.set_facecolor(BG)
    row_h = 1.0
    def window(ident):
        cur, segs = None, []
        for t, v in changes[ident]:
            t *= scale
            if t <= a.start:
                cur = v
            elif t < end:
                segs.append((t, v))
        return cur, segs

    heights = [2.0 if analog else 1.0 for analog, _ in rows]
    tops = [sum(heights[i:]) for i in range(len(rows))]
    overlay_colors = [ACCENT, "#e8b86a", "#7fc8a9"]
    for row, ((analog, row_ids), label) in enumerate(zip(rows, labels)):
        y0 = tops[row] - heights[row]
        if analog:
            full = max(2 ** vars_[i][1] - 1 for i in row_ids)
            for k, ident in enumerate(row_ids):
                cur, segs = window(ident)
                xs, ys = [], []
                for t, v in [(a.start, cur)] + segs:
                    if v is None or not all(c in "01" for c in v):
                        continue
                    xs.append(t)
                    ys.append(y0 + 1.6 * int(v, 2) / full)
                xs.append(end)
                ys.append(ys[-1] if ys else y0)
                ax.step(xs, ys, where="post", color=overlay_colors[k % 3], lw=1.2)
            ax.text(a.start - (end - a.start) * 0.01, y0 + 0.8, label, ha="right", va="center",
                    color=HEAD, fontsize=9, family="monospace")
            continue
        ident = row_ids[0]
        width = vars_[ident][1]
        cur, segs = window(ident)
        timeline = [(a.start, cur)] + segs
        timeline.append((end, None))
        ax.text(a.start - (end - a.start) * 0.01, y0 + 0.35, label, ha="right", va="center",
                color=HEAD, fontsize=9, family="monospace")
        for (t0, v), (t1, _) in zip(timeline, timeline[1:]):
            if v is None:
                continue
            if width == 1:
                if v in "1hH":
                    ys = 0.7
                elif v in "0lL":
                    ys = 0.0
                else:
                    ax.add_patch(plt.Rectangle((t0, y0), t1 - t0, 0.7, color="#c0504d", alpha=0.35, lw=0))
                    continue
                ax.plot([t0, t1], [y0 + ys, y0 + ys], color=ACCENT, lw=1.4, solid_capstyle="butt")
            else:
                known = all(c in "01" for c in v)
                d = min((t1 - t0) * 0.15, (end - a.start) * 0.004)
                xs = [t0, t0 + d, t1 - d, t1, t1 - d, t0 + d, t0]
                ys_ = [0.35, 0.7, 0.7, 0.35, 0.0, 0.0, 0.35]
                ax.fill([x for x in xs], [y0 + y for y in ys_],
                        color=RAISED if known else "#3a2326", ec=ACCENT if known else "#c0504d", lw=1.0)
                if (t1 - t0) > (end - a.start) * 0.012:
                    txt = str(int(v, 2)) if known else "?"
                    ax.text((t0 + t1) / 2, y0 + 0.35, txt, ha="center", va="center",
                            color=HEAD, fontsize=7.5, family="monospace")
        # vertical edges for 1-bit signals
        if width == 1:
            prev = cur
            for t, v in segs:
                if prev is not None and prev != v and v in "01" and prev in "01":
                    ax.plot([t, t], [y0, y0 + 0.7], color=ACCENT, lw=1.4)
                prev = v
    ax.set_xlim(a.start, end)
    ax.set_ylim(-0.3, nrows * row_h)
    ax.set_yticks([])
    for s in ("top", "right", "left"):
        ax.spines[s].set_visible(False)
    ax.spines["bottom"].set_color(LINE)
    ax.tick_params(axis="x", colors=MUTED, labelsize=8)
    ax.set_xlabel(f"time ({a.unit})", color=MUTED, fontsize=8)
    ax.grid(axis="x", color=LINE, lw=0.6)
    ax.set_axisbelow(True)
    if a.title:
        ax.set_title(a.title, color=HEAD, fontsize=11, loc="left", pad=10)
    fig.subplots_adjust(left=0.12, right=0.98, top=0.88 if a.title else 0.97, bottom=0.12)
    fig.savefig(a.png, facecolor=BG)
    print(f"wrote {a.png}")


if __name__ == "__main__":
    main()
