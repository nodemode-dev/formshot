# Watch movement, 3 cm across: striped bridges with polished bevels, ruby jewels in gold settings, blued screws, wheels showing in the gaps
blue_ = 0.8        # blue of the screws
@pixel(units=2, out="height kind stripe edge r")
def form(x, y):
    z, k, ed, rr = 0.12, 0, 0, 0
    for w in range(3):
        cx, cy, R = [(0.55, 1.15, 0.42), (1.5, 0.3, 0.36), (1.45, 1.35, 0.3)][w]
        dx, dy = x - cx, y - cy
        dx, dy = dx - 2 * round(dx / 2), dy - 2 * round(dy / 2)
        r, a = hypot(dx, dy), atan2(dy, dx) / 6.2832
        n = round(R * 130)
        e = R + 0.018 * smoothstep(abs(fract(a * n) - 0.5), 0.36, 0.2) - r
        sp = abs(fract(a * 5) - 0.5) * 6.2832 * r / 5
        if e > 0 and (r > R * 0.78 or r < 0.07 or sp > 6.2832 * r / 10 - 0.022):
            z, k, rr = 0.3 + 0.02 * w, 1, r * 90
    d = 9
    for c in range(5):
        cx, cy, R = [(0.4, 0.45, 0.42), (0.95, 0.35, 0.3), (1.05, 1.75, 0.36), (1.75, 1.0, 0.33), (1.7, 0.75, 0.3)][c]
        dx, dy = x - cx, y - cy
        dx, dy = dx - 2 * round(dx / 2), dy - 2 * round(dy / 2)
        q = hypot(dx, dy) - R
        t = clamp(0.5 + 0.5 * (d - q) / 0.12, 0, 1)
        d = mix(d, q, t) - 0.12 * t * (1 - t)
    e = -d
    st = 0
    if e > 0:
        z, k, ed = 0.62 + 0.2 * smoothstep(e, 0, 0.035), 2, smoothstep(e, 0.04, 0.03)
        st = fract((x + y) * 4)
    for c in range(8):
        cx, cy, kind = [(0.4, 0.45, 0), (0.95, 0.35, 0), (1.05, 1.75, 0), (1.75, 1.0, 0), (0.2, 0.25, 1), (1.1, 0.15, 1), (1.85, 0.72, 1), (0.85, 1.85, 1)][c]
        dx, dy = x - cx, y - cy
        dx, dy = dx - 2 * round(dx / 2), dy - 2 * round(dy / 2)
        r = hypot(dx, dy)
        if kind == 0:
            if r < 0.105:
                z, k, ed = 0.84 - 0.05 * smoothstep(r, 0.075, 0.07), 3, 0
            if r < 0.068:
                z, k = 0.8 + 0.06 * sqrt(1 - (r / 0.068) ** 2) - 0.12 * smoothstep(r, 0.02, 0.014), 4
        elif r < 0.07:
            sl = abs(dx * cos(c * 1.7) + dy * sin(c * 1.7))
            z, k, ed = 0.9 + 0.05 * smoothstep(r, 0.07, 0.055) - 0.12 * smoothstep(sl, 0.012, 0.008), 5, 0
        elif r < 0.085:
            z, k, ed = 0.6, 2, 0
    return z, k, st, ed, rr
m    = form()
fine = fbm(freq=110, octaves=3, gain=0.9, seed=706)
spot = 0.5 + 0.5 * sin(m.r * 6.2832)
def is_(n):
    return (0.5 - abs(m.kind - n)).threshold(0)
stripe = mix("#b9bbbc", "#eceded", (0.75 * m.stripe + 0.25 * fine).clamp())
col  = mix(mix("#8f8f8d", "#b5b4b0", fine), mix("#c39a4e", "#ecd08c", 0.4 * spot + 0.6 * fine), is_(1))
col  = mix(col, mix(stripe, "#f0eee8", m.edge), is_(2))
col  = mix(mix(col, "#eccb7e", is_(3)), mix("#b02345", "#d8486a", fine), is_(4))
col  = mix(col, mix("#9aa0a8", "#6f8fdc", blue_), is_(5))
material(relief=0.07, tile_size=0.03, base=surface(albedo=col, metallic=1 - is_(4), roughness=0.16 + 0.1 * m.stripe * is_(2) + 0.12 * fine - 0.08 * is_(4) - 0.06 * is_(5), height=m.height + 0.01 * m.stripe))
