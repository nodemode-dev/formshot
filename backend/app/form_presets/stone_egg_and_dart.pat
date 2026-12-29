# Egg and dart carving, 80 cm across: classical moulding in rows: smooth eggs in their shells with sharp darts between, a string of beads under each

worn = 0.3         # wear of the carving
@pixel(units=6, out="high part")
def mould(x, y):
    y = y + 0.62
    n = floor(y / 2)
    v = y / 2 - n
    s = x + 0.5 * (((n + 6) % 3) == 1)
    p = s - floor(s) - 0.5
    if v > 0.8:
        q = v - 0.89
        if abs(q) > 0.075:
            return 0.62, 0
        b = s * 3
        f = b - floor(b) - 0.5
        if ((floor(b) + 18) % 3) == 2:
            f = f * 1.0
            e = 1 - hypot(max(abs(f) - 0.2, 0) * 6, q * 14)
            return 0.35 + 0.35 * max(e, 0) ** 0.5, 1
        c = 1 - (q / 0.07) ** 2 - (f / 0.47) ** 2
        return 0.35 + 0.42 * max(c, 0) ** 0.5, 1
    if v < 0.07:
        return 0.75, 0
    w = (v - 0.07) / 0.73
    cy = (w - 0.3) / (0.62 if w > 0.3 else 0.62)
    r = hypot(p / (0.27 - 0.07 * w), cy)
    egg = max(1 - r * r, 0) ** 0.5
    R = hypot(p / (0.4 - 0.08 * w), (w - 0.3) / 0.72)
    shell = 0.3 * sqrt(max(1 - ((R - 0.96) / 0.14) ** 2, 0))
    a = 0.5 - abs(p)
    dart = max(0.36 * (1 - a / (0.03 + 0.07 * smoothstep(w, 1, 0.55))), 0) * smoothstep(w, 1, 0.94)
    roll = 0.25 * (1 - w)
    return max(0.12 + roll + 0.62 * egg, max(0.12 + roll + shell, 0.12 + roll + dart)), 2
m = mould()
d = fine_detail(size=0.02, specks=0.3, pits=0.08 + 0.2 * worn, seed=1503)
rock_ = palette(colors=[(0, "#ddd5c4"), (0.5, "#e8e2d5"), (0.8, "#cbbfa8"), (0.95, "#c9ab7c")], size=0.25, seed=1504) * (0.7 + 0.6 * d.tone)
w = weather(m.high, amount=0.45, seed=1505)
stone = mix(rock_, "#7d6c50", 0.6 * w.grime + 0.25 * (0.3 - m.high).smoothstep(0, 0.3))
material(relief=0.07, tile_size=0.8, base=surface(albedo=stone, roughness=0.62 + 0.18 * d.tone, height=m.high.blur(0.0008 + 0.004 * worn) + (0.02 + 0.04 * worn) * d.height))
