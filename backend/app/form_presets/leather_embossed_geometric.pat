# Embossed geometric leather, 20 cm across: nested hexagons pressed in three steps, midnight blue calf with a satin top
depth = 0.6        # depth of the pressing
@pixel(units=6, out="steps edge")
def press_(x, y):
    best, ox, oy = 9, 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        dx, dy = x - i - 0.5 * (j % 2), y - j
        d = max(abs(dx) , abs(dx) * 0.5 + abs(dy) * 0.75)
        if d < best:
            best, ox, oy = d, dx, dy
    d = best / 0.5
    s = 0
    e = 0
    for k in range(3):
        c = 0.93 - 0.27 * k
        s += smoothstep(d, c + 0.03, c - 0.03) * (1 - 2 * (k == 1)) * (0.6 + 0.2 * k)
        e = max(e, smoothstep(abs(d - c), 0.045, 0.01))
    tri = abs(atan2(oy, ox) / 1.0472 - floor(atan2(oy, ox) / 1.0472 + 0.5))
    s += 0.35 * smoothstep(tri, 0.05, 0.02) * (d < 0.36)
    return s, e
gr   = worley(scale=120, bend=0.6, seed=2731).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2732)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2733)
p    = press_()
col  = mix("#24304f", "#43578a", 0.35 * soft + 0.25 * gr + 0.35 * p.steps.clamp()) * (0.86 + 0.24 * fine)
rub  = p.edge * soft.smoothstep(0.42, 0.6)
col  = mix(col, "#7d8cb4", rub * 0.4)
material(relief=0.016, tile_size=0.2, base=surface(albedo=col, roughness=0.34 + 0.12 * fine + 0.12 * (1 - p.steps.clamp()), height=(0.3 + depth) * p.steps + 0.05 * gr + 0.04 * soft))
