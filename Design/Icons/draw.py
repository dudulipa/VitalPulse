"""Hand-drawn geometry for the VitalPulse icon set (24 grid, live area 2..22).

Run: python draw.py <out icons.json> [--sample]
Every shape is written here on the grid; helpers only combine or cut our own shapes.
Each icon records the SF Symbol(s) it replaces in "sf" (written to <out>.sfmap.json).
"""
import json
import math
import re
import sys

STYLE = "./icon-style.json"


def f(v):
    s = f"{v:.2f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


# ---------------- smooth subpaths ----------------
def rr(x, y, w, h, r):
    r = min(r, w / 2, h / 2)
    return (f"M{f(x + r)} {f(y)}H{f(x + w - r)}A{f(r)} {f(r)} 0 0 1 {f(x + w)} {f(y + r)}"
            f"V{f(y + h - r)}A{f(r)} {f(r)} 0 0 1 {f(x + w - r)} {f(y + h)}"
            f"H{f(x + r)}A{f(r)} {f(r)} 0 0 1 {f(x)} {f(y + h - r)}"
            f"V{f(y + r)}A{f(r)} {f(r)} 0 0 1 {f(x + r)} {f(y)}Z")


def circ(cx, cy, r):
    return (f"M{f(cx - r)} {f(cy)}A{f(r)} {f(r)} 0 1 0 {f(cx + r)} {f(cy)}"
            f"A{f(r)} {f(r)} 0 1 0 {f(cx - r)} {f(cy)}Z")


HEART = ("M12 20.6C11.6 20.6 11.2 20.5 10.9 20.2C6.1 16.3 2.5 13 2.5 8.9C2.5 6 4.8 3.6 7.6 3.6"
         "C9.4 3.6 11 4.5 12 5.9C13 4.5 14.6 3.6 16.4 3.6C19.2 3.6 21.5 6 21.5 8.9"
         "C21.5 13 17.9 16.3 13.1 20.2C12.8 20.5 12.4 20.6 12 20.6Z")


def xform(d, s, tx, ty):
    """Scale/translate an absolute M/L/C/H/V/Z path (no arcs)."""
    res, cmd, nums = [], None, []

    def flush():
        if cmd in ("M", "L", "C"):
            res.append(cmd + " ".join(f"{f(float(nums[i]) * s + tx)} {f(float(nums[i + 1]) * s + ty)}"
                                      for i in range(0, len(nums), 2)))
        elif cmd == "H":
            res.append("H" + " ".join(f(float(n) * s + tx) for n in nums))
        elif cmd == "V":
            res.append("V" + " ".join(f(float(n) * s + ty) for n in nums))
        elif cmd == "Z":
            res.append("Z")

    for tok in re.findall(r"[MLCHVZ]|-?\d*\.?\d+", d):
        if tok.isalpha():
            if cmd:
                flush()
            cmd, nums = tok, []
        else:
            nums.append(tok)
    flush()
    return "".join(res)


def heart(x, y, w):
    s = w / 19.0
    return xform(HEART, s, x - 2.5 * s, y - 3.6 * s)


# ---------------- polygons (for cut-outs) ----------------
def circle_pts(cx, cy, r, n=64):
    return [(cx + r * math.cos(2 * math.pi * i / n), cy + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def rr_pts(x, y, w, h, r, n=8):
    pts = []
    for (cx, cy, a0) in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def poly_d(pts):
    return "M" + "L".join(f"{f(x)} {f(y)}" for x, y in pts) + "Z"


def rot(pts, ang, cx=12, cy=12):
    a = math.radians(ang)
    c, s = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]


def clip(subject, window):
    """Sutherland-Hodgman: subject may be concave, window must be convex."""
    n = len(window)
    area = sum(window[i][0] * window[(i + 1) % n][1] - window[(i + 1) % n][0] * window[i][1] for i in range(n))
    if area < 0:
        window = window[::-1]
    out = subject
    for i in range(len(window)):
        a, b = window[i], window[(i + 1) % len(window)]
        inp, out = out, []
        if not inp:
            break

        def inside(p):
            return (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0]) >= 0

        def inter(p, q):
            x1, y1, x2, y2 = a[0], a[1], b[0], b[1]
            x3, y3, x4, y4 = p[0], p[1], q[0], q[1]
            den = (x1 - x2) * (y3 - y4) - (y1 - y2) * (x3 - x4)
            t = ((x1 - x3) * (y3 - y4) - (y1 - y3) * (x3 - x4)) / den
            return (x1 + t * (x2 - x1), y1 + t * (y2 - y1))

        prev = inp[-1]
        for cur in inp:
            if inside(cur):
                if not inside(prev):
                    out.append(inter(prev, cur))
                out.append(cur)
            elif inside(prev):
                out.append(inter(prev, cur))
            prev = cur
    return out


def band(p1, p2, w):
    (x1, y1), (x2, y2) = p1, p2
    L = math.hypot(x2 - x1, y2 - y1)
    nx, ny = -(y2 - y1) / L * w / 2, (x2 - x1) / L * w / 2
    ex, ey = (x2 - x1) / L * 3, (y2 - y1) / L * 3
    return [(x1 - ex + nx, y1 - ey + ny), (x2 + ex + nx, y2 + ey + ny), (x2 + ex - nx, y2 + ey - ny), (x1 - ex - nx, y1 - ey - ny)]


def bar_outline(points, w, n=8):
    """Closed outline of a polyline drawn with width w, round caps, miter joins."""
    h = w / 2
    norms = []
    for (x1, y1), (x2, y2) in zip(points[:-1], points[1:]):
        L = math.hypot(x2 - x1, y2 - y1)
        norms.append((-(y2 - y1) / L, (x2 - x1) / L))

    def side(sign):
        pts = []
        for i, p in enumerate(points):
            if i == 0 or i == len(points) - 1:
                nx, ny = norms[0] if i == 0 else norms[-1]
                pts.append((p[0] + sign * nx * h, p[1] + sign * ny * h))
            else:
                (ax, ay), (bx, by) = norms[i - 1], norms[i]
                mx, my = ax + bx, ay + by
                ml = math.hypot(mx, my)
                mx, my = mx / ml, my / ml
                d = h / max(0.35, (mx * ax + my * ay))
                pts.append((p[0] + sign * mx * d, p[1] + sign * my * d))
        return pts

    left, right = side(1), side(-1)

    def cap(p, nrm, sign):
        base = math.atan2(nrm[1] * sign, nrm[0] * sign)
        return [(p[0] + h * math.cos(base - math.pi * k / n), p[1] + h * math.sin(base - math.pi * k / n))
                for k in range(1, n)]

    return left + cap(points[-1], norms[-1], 1) + right[::-1] + cap(points[0], norms[0], -1)


def arrow_pts(angle, cx=12, cy=12, s=1.0):
    """Arrow pointing up (angle 0), rotated clockwise by angle degrees, centered on (cx, cy)."""
    base = [(0, -5.6), (4.4, -1.2), (1.15, -1.2), (1.15, 5.4), (-1.15, 5.4), (-1.15, -1.2), (-4.4, -1.2)]
    pts = [(cx + x * s, cy + y * s) for x, y in base]
    return rot(pts, angle, cx, cy)


CHECK_CUT = [(7.2, 12.6), (10.4, 15.8), (16.8, 9.4)]


# ---------------- shape records ----------------
def P(d, evenodd=False):
    s = {"tone": "glyph", "type": "path", "d": d}
    if evenodd:
        s["fillRule"] = "evenodd"
    return s


def BAR(d, w=2.4):
    return {"tone": "glyph", "type": "path", "d": d, "bar": w}


def C(cx, cy, r):
    return {"tone": "glyph", "type": "circle", "cx": cx, "cy": cy, "r": r}


def R(x, y, w, h, rx):
    return {"tone": "glyph", "type": "rect", "x": x, "y": y, "width": w, "height": h, "rx": rx}


def pl(pts):
    return "M" + "L".join(f"{f(x)} {f(y)}" for x, y in pts)


def slashed(parts, p1=(4, 4), p2=(20, 20), w=2.2, gap=1.6):
    """parts: list of (smooth_d, polygon_pts). Cuts a gap along the slash and adds the slash bar."""
    b = band(p1, p2, w + 2 * gap)
    out = []
    for d, pts in parts:
        hole = clip(pts, b)
        out.append(P(d + (poly_d(hole) if len(hole) > 2 else ""), evenodd=True))
    out.append(BAR(f"M{f(p1[0])} {f(p1[1])}L{f(p2[0])} {f(p2[1])}", w))
    return out


def figure(head, torso, limbs, s=1.0, dx=0.0, dy=0.0, tw=3.2, lw=2.4):
    """A figure: head (cx, cy, r), torso polyline, limb polylines. Optional scale about (12, 12)."""
    def T(p):
        return (12 + (p[0] - 12) * s + dx, 12 + (p[1] - 12) * s + dy)
    hx, hy = T(head[:2])
    out = [C(round(hx, 2), round(hy, 2), round(head[2] * s, 2))]
    out.append(BAR(pl([T(p) for p in torso]), max(2.2, round(tw * s, 2))))
    for limb in limbs:
        out.append(BAR(pl([T(p) for p in limb]), max(1.8, round(lw * s, 2))))
    return out


ICONS = []


def icon(name, label, group, sf, tags, shapes, sample=False):
    ICONS.append({"name": name, "label": label, "group": group, "tags": tags, "sf": sf,
                  "shapes": shapes, "_sample": sample})


# ============ figures shared by sports, tabs and journal ============
RUN = dict(head=(15.4, 4.7, 2.2), torso=[(13.4, 8.6), (10.6, 13.6)],
           limbs=[[(13, 8.9), (9.6, 9.9), (7.6, 12)], [(13.6, 9.4), (15.4, 11.8), (18.4, 11.6)],
                  [(10.8, 13.6), (14.2, 15.6), (13.2, 20.2)], [(10.6, 13.8), (8.8, 17.2), (4.8, 17.8)]])
WALK = dict(head=(13, 4.4, 2.1), torso=[(12.5, 8.4), (11.6, 13.4)],
            limbs=[[(12.3, 9), (14.4, 11.6), (16.4, 12.4)], [(12.1, 9), (9.8, 10.8), (8.8, 13.4)],
                   [(11.6, 13.6), (13.8, 16.4), (14.6, 20.4)], [(11.4, 13.8), (10, 17.2), (8.2, 20.2)]])
LIFT = dict(head=(12, 4.6, 2.1), torso=[(12, 9.8), (12, 14.2)],
            limbs=[[(10.4, 11.4), (8.2, 9.6)], [(13.6, 11.4), (15.8, 9.6)],
                   [(12, 14.4), (9.2, 17), (9.2, 20.4)], [(12, 14.4), (14.8, 17), (14.8, 20.4)]])

# ======================= metrics =======================
icon("heart", "Heart rate", "metrics", ["heart.fill"], ["bpm", "pulse", "fc"], [P(HEART)], sample=True)
icon("hrv", "HRV", "metrics", ["waveform.path.ecg"], ["vfc", "sdnn", "ecg"],
     [BAR("M3.4 12.5H7.2L9.2 8L12.6 17L15.2 10.5L16.6 12.5H20.6", 2.4)], sample=True)
icon("sleep", "Sleep", "metrics", ["bed.double.fill"], ["bed", "sono"],
     [P(rr(3, 5, 2.6, 15.5, 1.3)), P(rr(3, 12.6, 18, 4.6, 1.6)), R(18.4, 15, 2.6, 5.5, 1.3),
      R(6.8, 9, 4.4, 4.2, 1.6), R(13, 9.4, 8, 4.2, 1.6)], sample=True)
FLAME = ("M12.4 2.5C13 5.5 11.1 7.1 9.4 8.9C7.7 10.7 5.5 12.6 5.5 15.4C5.5 19 8.4 21.5 12 21.5"
         "C15.6 21.5 18.5 19 18.5 15.4C18.5 12.1 16.5 9.8 15.1 8.3C14.8 9.9 14.1 10.9 13.1 11.5"
         "C13.4 8.1 12.9 4.9 12.4 2.5Z"
         "M12 19.6C10.4 19.6 9.2 18.5 9.2 17C9.2 15.4 10.5 14.4 11.6 13C12.2 14.2 13.1 14.6 13.8 15.6"
         "C14.4 16.4 14.7 17 14.7 17.6C14.7 18.7 13.5 19.6 12 19.6Z")
icon("flame", "Calories / fatigue", "metrics", ["flame.fill"], ["kcal", "atl"], [P(FLAME, True)], sample=True)
icon("temperature", "Temperature", "metrics", ["thermometer.medium"], ["febre", "sick"],
     [P("M10.2 2.6A2.3 2.3 0 0 1 12.5 4.9V12.9A4.3 4.3 0 1 1 7.9 12.9V4.9A2.3 2.3 0 0 1 10.2 2.6Z"),
      BAR("M16 5.2H19", 2), BAR("M16 8.8H19", 2), BAR("M16 12.4H17.8", 2)], sample=True)
icon("drop", "Hydration", "journal", ["drop.fill"], ["agua", "water"],
     [P("M12 2.6C12.4 2.6 12.7 2.8 12.9 3.1C14.5 5.5 19 10.7 19 14.5A7 7 0 0 1 5 14.5"
        "C5 10.7 9.5 5.5 11.1 3.1C11.3 2.8 11.6 2.6 12 2.6Z")], sample=True)
icon("heart-circle", "Heart rate (workout)", "metrics", ["heart.circle.fill"], ["bpm", "zones"],
     [P(circ(12, 12, 10) + heart(7, 7.6, 10), True)])
icon("heart-down", "Resting heart rate", "metrics", ["arrow.down.heart.fill"], ["rhr", "repouso"],
     [P(HEART + poly_d(arrow_pts(180, 12, 12.9, 0.78)), True)])
icon("respiration", "Respiration", "metrics", ["wind"], ["lungs", "resp/min"],
     [P("M9.6 8.2C10.3 7.9 10.8 8.4 10.8 9.2V18.6C10.8 19.9 9.6 20.9 8.3 20.6L5.4 19.9"
        "C4.1 19.6 3.2 18.4 3.3 17.1L3.8 12.8C4.1 10.3 6.8 9 9.6 8.2Z"),
      P("M14.4 8.2C13.7 7.9 13.2 8.4 13.2 9.2V18.6C13.2 19.9 14.4 20.9 15.7 20.6L18.6 19.9"
        "C19.9 19.6 20.8 18.4 20.7 17.1L20.2 12.8C19.9 10.3 17.2 9 14.4 8.2Z"),
      BAR("M12 3.2V10.6", 1.8)])
icon("battery", "Body Battery", "metrics", ["bolt.circle.fill"], ["energia", "readiness"],
     [P(circ(12, 12, 10) + poly_d([(13.4, 5.4), (7.6, 13.2), (11.3, 13.2), (10.6, 18.6), (16.4, 10.8), (12.7, 10.8)]), True)])
BOLT = [(13.8, 2.6), (5.4, 13.6), (11.2, 13.6), (10.2, 21.4), (18.6, 10.4), (12.8, 10.4)]
icon("bolt", "Active energy", "metrics", ["bolt.fill"], ["energia ativa"], [P(poly_d(BOLT))])
icon("bolt-off", "No battery data", "metrics", ["bolt.slash.fill"], ["sem dados"],
     slashed([(poly_d(BOLT), BOLT)], (4.2, 3.6), (19.8, 20.4)))
icon("charge", "Charged", "metrics", ["arrow.up.right.circle.fill"], ["carga", "up"],
     [P(circ(12, 12, 10) + poly_d(arrow_pts(45, 12, 12, 0.95)), True)])
icon("drain", "Drained", "metrics", ["arrow.down.right.circle.fill"], ["descarga", "down"],
     [P(circ(12, 12, 10) + poly_d(arrow_pts(135, 12, 12, 0.95)), True)])
icon("clock", "Duration", "metrics", ["clock.fill"], ["tempo", "time"],
     [P(circ(12, 12, 10) + poly_d(bar_outline([(12, 6.6), (12, 12), (15.6, 14.2)], 2.2)), True)])


def gauge_needle(angle_deg, cx, cy, L=5.6):
    a = math.radians(angle_deg)
    ux, uy = math.cos(a), math.sin(a)
    nx, ny = -uy, ux
    pts = []
    for k in range(0, 13):  # rounded base (r 1.7), back half
        t = math.pi / 2 + math.pi * k / 12
        pts.append((cx + 1.7 * (ux * math.cos(t) + nx * math.sin(t)), cy + 1.7 * (uy * math.cos(t) + ny * math.sin(t))))
    pts += [(cx + ux * L - nx * 0.5, cy + uy * L - ny * 0.5), (cx + ux * (L + 0.4), cy + uy * (L + 0.4)),
            (cx + ux * L + nx * 0.5, cy + uy * L + ny * 0.5)]
    return pts


icon("gauge", "Readiness", "metrics", ["gauge.with.dots.needle.33percent"], ["calibration", "score"],
     [P(circ(12, 12, 10) + poly_d(gauge_needle(235, 12, 12.6)) +
        "".join(circ(round(12 + 6.9 * math.cos(math.radians(a)), 2), round(12.6 + 6.9 * math.sin(math.radians(a)), 2), 1.05)
                for a in (180, 270, 315, 360)), True)])
icon("weight", "Weight", "metrics", ["scalemass.fill"], ["peso", "kg"],
     [P(circ(12, 5.2, 2.9) + circ(12, 5.2, 1.3), True),
      P("M6.6 8.4H17.4C18.4 8.4 19.2 9.1 19.4 10.1L20.9 18.6C21.1 19.9 20.2 21 18.9 21H5.1"
        "C3.8 21 2.9 19.9 3.1 18.6L4.6 10.1C4.8 9.1 5.6 8.4 6.6 8.4Z" + rr(8.2, 12, 7.6, 2.2, 1.1), True)])
icon("route", "Distance", "metrics", ["point.topleft.down.curvedto.point.bottomright.up"], ["distancia", "km"],
     [C(5.4, 5.6, 2.6), C(18.6, 18.4, 2.6), BAR("M8 5.6H14.6A3.2 3.2 0 0 1 14.6 12H9.4A3.2 3.2 0 0 0 9.4 18.4H16", 2)])
icon("map", "Map", "metrics", ["map.fill"], ["gps", "mapa"],
     [P("M3 6.4C3 5.8 3.4 5.2 4 5L8.4 3.4V19.4L4.4 20.9C3.7 21.1 3 20.6 3 19.9Z"),
      P("M10.1 3.4L13.9 4.8V20.6L10.1 19.2Z"),
      P("M15.6 4.6L19.6 3.1C20.3 2.9 21 3.4 21 4.1V17.6C21 18.2 20.6 18.8 20 19L15.6 20.6Z")])
NAV = ("M19.2 3.8L4.8 10.2C3.9 10.6 4 11.9 5 12.1L11 13L11.9 19C12.1 20 13.4 20.1 13.8 19.2L20.2 4.8"
       "C20.5 4.1 19.9 3.5 19.2 3.8Z")
NAV_PTS = [(19.2, 3.8), (4.8, 10.2), (4.4, 11.2), (5, 12.1), (11, 13), (11.9, 19), (12.9, 19.7), (13.8, 19.2), (20.2, 4.8)]
icon("gps-off", "No GPS route", "metrics", ["location.slash.fill"], ["sem gps"],
     slashed([(NAV, NAV_PTS)], (3.6, 4.2), (19.6, 20.4)))

# ======================= navigation (dock) =======================
icon("vitals", "Vitals", "navigation", ["heart.text.square.fill", "heart.text.square"], ["tab", "saude"],
     [P(rr(3, 3, 18, 18, 4.5) + heart(6.4, 5.8, 5.8) + rr(6.4, 12.8, 11.2, 2, 1) + rr(6.4, 16.4, 7, 2, 1), True)],
     sample=True)
icon("journal", "Journal", "navigation", ["book.closed.fill"], ["diario", "tab"],
     [P(rr(4.6, 2.6, 14.8, 18.8, 2.8) + rr(7.4, 5, 1.8, 14, 0.9) + rr(11.2, 6.4, 5.4, 2, 1), True)])
icon("timeline", "Timeline", "navigation", ["bolt.horizontal.fill"], ["tab", "24h"],
     [BAR("M3.4 15.4C5.6 10.4 8.2 8.6 10.6 11.8C12.9 14.9 15.6 15.2 20.6 8.6", 2.8)])
icon("stress", "Stress", "navigation", [], ["tab", "estresse"],
     [P(circ(12, 12, 10) + poly_d(bar_outline([(5.6, 12.4), (8.2, 12.4), (9.8, 8.6), (12.6, 15.8), (14.4, 10.4),
                                                (15.6, 12.4), (18.4, 12.4)], 1.9)), True)])
icon("run", "Running", "sports", ["figure.run"], ["corrida", "activity", "tab"], figure(**RUN), sample=True)

# ======================= sports =======================
icon("run-circle", "Workouts", "sports", ["figure.run.circle"], ["treinos"],
     [P(circ(12, 12, 10) + circ(12, 12, 8.2), True)] + figure(**RUN, s=0.66, dx=-0.3, dy=0.2, tw=2.6, lw=1.9))
icon("walk", "Walking", "sports", ["figure.walk"], ["caminhada", "passos", "steps"], figure(**WALK))
icon("hiking", "Hiking", "sports", ["figure.hiking"], ["trilha"],
     figure(**WALK) + [R(7, 8, 3.2, 5.2, 1.3), BAR("M17.4 11.6L18.2 20.6", 1.8)])
icon("strength", "Strength", "sports", ["figure.strengthtraining.traditional"], ["musculacao", "dor muscular"],
     figure(**LIFT) + [BAR("M5.6 9.4H18.4", 1.8), R(3, 6.2, 2.6, 6.4, 1.2), R(18.4, 6.2, 2.6, 6.4, 1.2)])
icon("dumbbell", "Weights", "sports", ["dumbbell.fill"], ["halter", "forca"],
     [R(2.4, 8.6, 3, 6.8, 1), R(4.6, 6, 3.8, 12, 1.6), R(8, 10.9, 8, 2.2, 0.5),
      R(15.6, 6, 3.8, 12, 1.6), R(18.6, 8.6, 3, 6.8, 1)])
icon("cycling", "Cycling", "sports", ["figure.outdoor.cycle"], ["ciclismo", "bike"],
     [P(circ(5.9, 16.6, 3.8) + circ(5.9, 16.6, 2), True), P(circ(18.1, 16.6, 3.8) + circ(18.1, 16.6, 2), True),
      C(14, 4.6, 2.1), BAR("M12.8 8.2L9.8 11.8", 3), BAR("M12.6 8.6L16.2 10.6", 2.2),
      BAR("M9.8 11.8L13.4 13.4L12 16.4", 2.4)])
icon("swimming", "Swimming", "sports", ["figure.pool.swim"], ["natacao", "swim"],
     [C(17.6, 9.8, 2.2), BAR("M14.4 11.6L8.6 13", 3), BAR("M13.2 11.2L15.8 6.6L19.8 6", 2.2),
      BAR("M8.6 13L4.4 12.2", 2.2), BAR("M8.4 13.2L4.8 14.8", 2.2),
      BAR("M3.2 18.8C4.6 17.6 6 17.6 7.4 18.8C8.8 20 10.2 20 11.6 18.8C13 17.6 14.4 17.6 15.8 18.8"
          "C17.2 20 18.6 20 20 18.8", 2)])
icon("yoga", "Yoga", "sports", ["figure.yoga"], ["ioga", "tree"],
     [C(12, 7.2, 1.8), BAR("M12 11.2V14.6", 3.2), BAR("M10.8 10.6L7.8 7.2L11 3.4", 2.2),
      BAR("M13.2 10.6L16.2 7.2L13 3.4", 2.2), BAR("M12 14.6V20.6", 2.4), BAR("M12 14.6L15.6 16.2L12.8 17.6", 2.2)])
icon("pilates", "Pilates", "sports", ["figure.pilates"], ["solo", "mat"],
     [C(5.4, 15.4, 2.1), BAR("M8.8 15.8H13.4", 3), BAR("M13.4 15.8L18.6 6.8", 2.4),
      BAR("M9.8 14.6L11.6 10.6", 2), BAR("M3 19.8H21", 1.8)])
icon("core", "Core training", "sports", ["figure.core.training"], ["prancha", "plank"],
     [C(18, 9.4, 2.1), BAR("M15.4 11.4L5.2 15.6", 3), BAR("M14.8 12.2L14.6 16.4L17.6 16.4", 2.2),
      BAR("M3 19.6H21", 1.8)])
icon("elliptical", "Elliptical", "sports", ["figure.elliptical"], ["eliptico"],
     [C(11.6, 4.4, 2), BAR("M11.2 8L10.6 12.8", 3), BAR("M11.4 8.8L14.6 10.8L17.4 7.4", 2.2),
      BAR("M18 4.4V12", 1.8), BAR("M10.6 13L13.6 15.6L13.2 18.6", 2.2), BAR("M10.4 13.2L8 16L7.4 18.6", 2.2),
      BAR("M4.6 20.6H19.4", 1.8)])
icon("rower", "Rowing", "sports", ["figure.rower"], ["remo"],
     [C(7.6, 5.6, 2.1), BAR("M8.4 9.2L10.2 14.2", 3), BAR("M9 10L14.4 10.6", 2.2),
      BAR("M10.4 14.4L15 11.8L18.2 15.4", 2.4), BAR("M3 19.6H21", 1.8)])
icon("soccer", "Soccer", "sports", ["figure.soccer"], ["futebol"],
     figure(head=(12.2, 4.4, 2.1), torso=[(10.8, 8.2), (9, 13)],
            limbs=[[(10.6, 8.6), (7.4, 9.6), (5.4, 12)], [(11.2, 9), (13.6, 11.2), (16, 10.6)],
                   [(9, 13.2), (7.2, 16.8), (4.4, 18.6)], [(9.2, 13.2), (12.8, 15.4), (14.4, 17.4)]])
     + [C(18.8, 18.4, 2.6)])
icon("tennis", "Tennis", "sports", ["figure.tennis"], ["tenis"],
     figure(head=(8.4, 5, 2.1), torso=[(8.4, 8.8), (8.8, 13.6)],
            limbs=[[(9, 9.4), (12.4, 11.2)], [(8, 9.4), (5.4, 11.6)],
                   [(8.8, 13.8), (11.4, 16.6), (11, 20.4)], [(8.6, 13.8), (6.6, 17.2), (4.4, 19)]])
     + [P(circ(17.4, 6.4, 3.8) + circ(17.4, 6.4, 2.1), True), BAR("M14.7 9.1L12.6 11.2", 2)])
icon("stairs", "Stair stepper", "sports", ["figure.stair.stepper"], ["escada"],
     [BAR("M3.4 20.4H8V16.4H12.6V12.4H17.2V8.4H20.6", 2)]
     + figure(head=(7.6, 4.4, 1.9), torso=[(7.4, 7.8), (7.6, 11.8)],
              limbs=[[(7.6, 8.4), (10, 10)], [(7.2, 8.4), (5, 10.4)],
                     [(7.8, 11.8), (10.6, 12.4), (11, 14)], [(7.4, 12), (6.2, 15.4), (6, 18.2)]], tw=2.8, lw=2.2))
icon("stretch", "Stretching", "sports", ["figure.cooldown"], ["alongamento", "mobilidade"],
     figure(head=(12.8, 4.4, 2), torso=[(12, 8), (10.6, 13)],
            limbs=[[(12.2, 8.4), (16.4, 5.2)], [(11.4, 8.8), (9, 11.2)],
                   [(10.6, 13.2), (6.4, 20.2)], [(10.8, 13.2), (16.2, 16.6), (16.6, 20.2)]]))
icon("cardio", "Mixed cardio", "sports", ["figure.mixed.cardio"], ["cardio", "hiit"],
     figure(head=(12, 4, 2), torso=[(12, 8.6), (12, 13.4)],
            limbs=[[(11, 8.6), (6.6, 5.8)], [(13, 8.6), (17.4, 5.8)], [(12, 13.4), (8, 20.4)], [(12, 13.4), (16, 20.4)]]))

# ======================= journal tags =======================
icon("coffee", "Late caffeine", "journal", ["cup.and.saucer.fill"], ["cafe", "cafeina"],
     [P("M3.8 7.6H16.6V12.6A5 5 0 0 1 11.6 17.6H8.8A5 5 0 0 1 3.8 12.6Z"),
      BAR("M16.6 9H17.8A2.2 2.2 0 0 1 17.8 13.4H16.4", 1.8), R(2.6, 19, 15.8, 2.4, 1.2),
      BAR("M8.2 3V4.6", 1.8), BAR("M12.2 3V4.6", 1.8)])
icon("wine", "Alcohol", "journal", ["wineglass.fill"], ["alcool", "vinho"],
     [P("M7.2 2.8H16.8C17.2 2.8 17.5 3.1 17.5 3.5L17.6 7.8C17.6 11 15.2 13.4 12 13.4"
        "C8.8 13.4 6.4 11 6.4 7.8L6.5 3.5C6.5 3.1 6.8 2.8 7.2 2.8Z"),
      BAR("M12 13V20.4", 2), BAR("M8 20.6H16", 2)])
icon("brain", "Mental stress", "journal", ["brain.head.profile"], ["mente", "estresse mental"],
     [P("M11.4 2.6C16.4 2.6 20 6.2 20.1 10.4L21.3 13.3C21.5 13.8 21.2 14.4 20.6 14.4H19.8V16.8"
        "C19.8 17.9 18.9 18.8 17.8 18.8H15.6V21.4H6.8V17.4C4.6 15.9 3.2 13.4 3.2 10.6C3.2 6.2 6.9 2.6 11.4 2.6Z"
        + poly_d(bar_outline([(6.6, 11.6), (8.8, 8.4), (11, 11.6), (13.2, 8.4), (15.4, 11.6)], 1.9)), True)])
icon("meal", "Late meal", "journal", ["fork.knife"], ["refeicao", "comida"],
     [BAR("M4.6 3.4V8A3.2 3.2 0 0 0 11 8V3.4", 1.8), BAR("M7.8 3.4V8", 1.8), BAR("M7.8 10.6V20.6", 2.2),
      P("M16.8 2.8C18.8 3.6 19.6 6.4 19.6 10.6C19.6 11.7 18.9 12.4 17.9 12.4H16.8Z"), BAR("M17.4 12V20.6", 2.2)])

# ======================= status =======================
icon("check-circle", "OK", "status", ["checkmark.circle.fill"], ["ok", "meta atingida"],
     [P(circ(12, 12, 10) + poly_d(bar_outline(CHECK_CUT, 2.4)), True)])
icon("circle", "Not reached", "status", ["circle"], ["meta", "pendente"],
     [P(circ(12, 12, 9.8) + circ(12, 12, 7.8), True)])
icon("alert-circle", "Attention", "status", ["exclamationmark.circle.fill"], ["atencao"],
     [P(circ(12, 12, 10) + rr(10.85, 6, 2.3, 7.6, 1.15) + circ(12, 16.9, 1.35), True)])
icon("warning", "Warning", "status", ["exclamationmark.triangle.fill"], ["erro", "alerta"],
     [P("M10.3 4C11.1 2.6 12.9 2.6 13.7 4L20.9 16.9C21.7 18.3 20.7 20 19.1 20H4.9C3.3 20 2.3 18.3 3.1 16.9Z"
        + rr(10.9, 8, 2.2, 6.2, 1.1) + circ(12, 16.6, 1.25), True)])
icon("minus-circle", "No data", "status", ["minus.circle.fill"], ["neutro"],
     [P(circ(12, 12, 10) + rr(7, 10.9, 10, 2.2, 1.1), True)])
icon("info", "Info", "status", ["info.circle.fill"], ["informacao"],
     [P(circ(12, 12, 10) + circ(12, 7.4, 1.35) + rr(10.85, 10.2, 2.3, 7.6, 1.15), True)])
SEAL = [(12 + (9.2 + 0.8 * math.cos(12 * t)) * math.cos(t), 12 + (9.2 + 0.8 * math.cos(12 * t)) * math.sin(t))
        for t in [2 * math.pi * i / 96 for i in range(96)]]
icon("seal-check", "Verified", "status", ["checkmark.seal.fill"], ["verificado"],
     [P(poly_d(SEAL) + poly_d(bar_outline(CHECK_CUT, 2.4)), True)])

# ======================= data & app =======================
PROFILE_BODY = clip(rr_pts(4.6, 14.6, 14.8, 12, 6), circle_pts(12, 12, 6.4))
icon("profile", "Profile", "app", ["person.crop.circle"], ["perfil", "conta"],
     [P(circ(12, 12, 10) + circ(12, 12, 8), True), C(12, 9.2, 3.3), P(poly_d(PROFILE_BODY))])
icon("target", "Goals", "app", ["target"], ["metas", "alvo"],
     [P(circ(12, 12, 9.8) + circ(12, 12, 7.6) + circ(12, 12, 5.2) + circ(12, 12, 2.9), True), C(12, 12, 1.3)])
icon("formula", "Formulas", "app", ["function"], ["calculo", "f(x)"],
     [BAR("M12.6 4C11 3.6 9.8 4.3 9.4 5.9L7.2 17.6C6.8 19.4 5.6 20.2 4 19.8", 2.2), BAR("M6.4 9.4H11.6", 2.2),
      BAR("M14 12L19.6 19", 2.2), BAR("M19.6 12L14 19", 2.2)])
icon("clipboard", "Raw audit", "app", ["list.bullet.clipboard"], ["auditoria", "lista"],
     [P(rr(4, 4.2, 16, 17.6, 3) + circ(8, 10.4, 1.1) + rr(10.4, 9.4, 6.2, 2, 1) + circ(8, 14.2, 1.1)
        + rr(10.4, 13.2, 6.2, 2, 1) + circ(8, 18, 1.1) + rr(10.4, 17, 4.2, 2, 1), True), R(8, 2.4, 8, 3.6, 1.4)])
icon("stethoscope", "Diagnostics", "app", ["stethoscope"], ["diagnostico"],
     [BAR("M6 3.4V8A4.5 4.5 0 0 0 15 8V3.4", 2.2), BAR("M10.5 12.5V15.2A4.3 4.3 0 0 0 19.1 15.2V13.4", 2.2),
      C(19.1, 11, 2.6)])
icon("storage", "Local cache", "app", ["internaldrive.fill"], ["armazenamento", "cache"],
     [P(rr(2.5, 6.5, 19, 11, 3) + circ(17, 12, 1.3) + rr(5.6, 11, 7, 2, 1), True)])
DRIVE = rr_pts(2.5, 4.5, 15.5, 10, 2.6)
icon("backup-check", "Backup OK", "app", ["externaldrive.badge.checkmark"], ["backup", "salvo"],
     [P(rr(2.5, 4.5, 15.5, 10, 2.6) + poly_d(clip(DRIVE, circle_pts(17, 17, 6.6))) + rr(5.4, 8.5, 5.6, 2, 1), True),
      P(circ(17, 17, 5) + poly_d(bar_outline([(14.7, 17.1), (16.3, 18.7), (19.3, 15.6)], 1.9)), True)])
DOC = rr_pts(4.5, 2.5, 13, 17.5, 2.6)
icon("doc-export", "Export backup", "app", ["doc.badge.arrow.up.fill"], ["exportar", "json"],
     [P(rr(4.5, 2.5, 13, 17.5, 2.6) + poly_d(clip(DOC, circle_pts(17, 17, 6.6))) + rr(7.5, 6.5, 7, 1.9, 0.95)
        + rr(7.5, 10.2, 4.4, 1.9, 0.95), True),
      P(circ(17, 17, 5) + poly_d(arrow_pts(0, 17, 17, 0.56)), True)])
icon("report", "Calculations", "app", ["chart.bar.doc.horizontal"], ["relatorio", "calculos"],
     [P(rr(4, 2.5, 16, 19, 3) + rr(7.5, 7, 9, 2, 1) + rr(7.5, 11, 6, 2, 1) + rr(7.5, 15, 7.6, 2, 1), True)])
icon("history", "History", "app", ["chart.xyaxis.line"], ["historico", "grafico"],
     [BAR("M3.6 3.6V20.4H20.4", 2.2), BAR("M7.6 15.4L11 11L14 13.6L19.4 7", 2.2)])
icon("trend", "Trend", "app", ["chart.line.uptrend.xyaxis"], ["tendencia", "evolucao"],
     [BAR("M3.6 3.6V20.4H20.4", 2.2), BAR("M7.4 16L11.4 11.6L14.2 14L19.2 8.2", 2.2), BAR("M15.8 7.6H19.6V11.4", 2.2)])
icon("bars", "Summary", "app", ["chart.bar.fill"], ["resumo", "barras"],
     [R(3.5, 12, 4.6, 8.5, 1.6), R(9.7, 7.5, 4.6, 13, 1.6), R(15.9, 3.5, 4.6, 17, 1.6)])
icon("calendar", "Calendar", "app", ["calendar"], ["data", "dia"],
     [P(rr(3, 4.6, 18, 16.6, 3) + "".join(rr(x, y, 3, 2.6, 0.9) for y in (10.4, 15) for x in (6.2, 10.5, 14.8)), True),
      BAR("M8 3.2V6.2", 2.2), BAR("M16 3.2V6.2", 2.2)])
icon("watch-off", "No Apple Watch data", "app", ["applewatch.slash"], ["sem relogio", "calibrando"],
     slashed([(rr(5.6, 6, 12.8, 12, 3.4), rr_pts(5.6, 6, 12.8, 12, 3.4)),
              (rr(8, 2.4, 8, 4.4, 1.4), rr_pts(8, 2.4, 8, 4.4, 1.4)),
              (rr(8, 17.2, 8, 4.4, 1.4), rr_pts(8, 17.2, 8, 4.4, 1.4)),
              (rr(18.8, 9.8, 1.8, 3.4, 0.9), rr_pts(18.8, 9.8, 1.8, 3.4, 0.9))],
             (3.6, 3.6), (20.4, 20.4), gap=1.2))
icon("sync", "Sync", "actions", ["arrow.triangle.2.circlepath"], ["sincronizar", "atualizar"],
     [BAR("M5 12A7 7 0 0 1 17.9 8.2", 2.2), BAR("M18.2 4.4V8.4H14.2", 2.2),
      BAR("M19 12A7 7 0 0 1 6.1 15.8", 2.2), BAR("M5.8 19.6V15.6H9.8", 2.2)])

# ======================= generic actions =======================
icon("chevron-left", "Back", "actions", ["chevron.left"], ["anterior"], [BAR("M14.8 5L8 12L14.8 19", 2.6)])
icon("chevron-right", "Forward", "actions", ["chevron.right"], ["proximo", "abrir"], [BAR("M9.2 5L16 12L9.2 19", 2.6)])
icon("check", "Check", "actions", ["checkmark"], ["ok", "selecionado"], [BAR("M4.6 12.6L9.6 17.6L19.4 6.6", 2.6)])
icon("refresh", "Refresh", "actions", ["arrow.clockwise"], ["recarregar", "tentar novamente"],
     [BAR("M18.8 13.2A6.8 6.8 0 1 1 12 6.4", 2.4), BAR("M12 3.4L15 6.4L12 9.4", 2.4)])
TRAY = "M8.6 10.4H7A2 2 0 0 0 5 12.4V18.6A2 2 0 0 0 7 20.6H17A2 2 0 0 0 19 18.6V12.4A2 2 0 0 0 17 10.4H15.4"
icon("share", "Export", "actions", ["square.and.arrow.up"], ["compartilhar", "exportar"],
     [BAR(TRAY, 2.2), BAR("M12 14.4V4.2", 2.2), BAR("M8.6 7.4L12 4L15.4 7.4", 2.2)])
icon("import", "Import", "actions", ["square.and.arrow.down"], ["importar", "restaurar"],
     [BAR(TRAY, 2.2), BAR("M12 3.4V13.4", 2.2), BAR("M8.6 10.2L12 13.6L15.4 10.2", 2.2)])
icon("list", "List view", "actions", ["list.bullet"], ["compacto", "lista"],
     [C(5, 6.5, 1.5), C(5, 12, 1.5), C(5, 17.5, 1.5), BAR("M9.4 6.5H19.6", 2.2), BAR("M9.4 12H19.6", 2.2),
      BAR("M9.4 17.5H19.6", 2.2)])
icon("grid", "Grid view", "actions", ["square.grid.2x2"], ["grade", "cards"],
     [R(3.4, 3.4, 7.6, 7.6, 2.2), R(13, 3.4, 7.6, 7.6, 2.2), R(3.4, 13, 7.6, 7.6, 2.2), R(13, 13, 7.6, 7.6, 2.2)])
icon("play", "Start", "actions", ["play.fill"], ["inicio", "start"],
     [P("M7.4 5.2C7.4 4 8.7 3.3 9.7 4L19 10.7C19.9 11.3 19.9 12.7 19 13.3L9.7 20C8.7 20.7 7.4 20 7.4 18.8Z")])
icon("flag", "Finish", "actions", ["flag.fill"], ["fim", "chegada"],
     [BAR("M6 4.2V20.6", 2.2),
      P("M7 4.4C10.5 2.6 13.5 6.6 18.6 4.8C19.3 4.6 20 5.1 20 5.8V13.4C20 13.9 19.7 14.3 19.2 14.5"
        "C14 16.4 10.6 12.4 7 14.2Z")])


def main():
    out = sys.argv[1]
    sample = "--sample" in sys.argv
    sel = [i for i in ICONS if i["_sample"] or not sample]
    icons = [{k: v for k, v in i.items() if k not in ("_sample", "sf")} for i in sel]
    doc = {"package": {"name": "vitalpulse-icons", "version": "1.0.0"}, "framework": "svg",
           "style": STYLE, "icons": icons}
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(doc, fh, indent=2)
    with open(out.replace(".json", ".sfmap.json"), "w", encoding="utf-8") as fh:
        json.dump({i["name"]: i["sf"] for i in sel}, fh, indent=2)
    print(f"{len(icons)} icons -> {out}")


if __name__ == "__main__":
    main()
