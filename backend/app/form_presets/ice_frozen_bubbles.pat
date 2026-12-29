# Frozen methane bubbles, 1.2 m across: stacks of flat white bubbles caught in deep blue lake ice, one above the other, thin cracks
@pixel(units=5, out="white top")
def gas(x, y):
    white, top = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 5, gy % 5
            dx = x - gx - 0.5 - 0.6 * (rnd(a, b, 237) - 0.5)
            dy = y - gy - 0.5 - 0.6 * (rnd(a, b, 238) - 0.5)
            q, w = rnd(a, b, 239), rnd(a, b, 240)
            t = 0.0 + 6.283 * (rnd(a, b, 241) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 5
            if w > 0.2:
                s = 0.16 + 0.3 * q
                for m in range(4):
                    o = 0.1 * m * (0.6 + w)
                    rad = s * (0.45 + 0.7 * rnd(a + 7 * m, b, 231)) * (1 - 0.1 * m)
                    ex = dx - 0.35 * o * cos(t) - 0.05 * (rnd(a, b + 7 * m, 232) - 0.5)
                    ey = dy - 0.35 * o * sin(t) - 0.05 * (rnd(a + 7 * m, b + 1, 232) - 0.5)
                    e = hypot(ex, ey) / rad + 0.07 * noise(x, y, 0.3, 0.3, 233 + m)
                    z = smoothstep(e, 1.0, 0.93) * (0.42 + 0.58 * smoothstep(e, 0.55, 0.97)) * (1 - 0.23 * m)
                    if m == 0:
                        top = max(top, smoothstep(e, 1, 0.94))
                    white = max(white, z)
    return white, top
clear = 0.55       # how clear and dark the ice is
g    = gas()
c1   = fractures(mode="lines", count=4, angle=20, angle_spread=140, strands=2, width=0.003, width_var=0.8, wiggle=0.35, branches=0.6, reach=0.12, seed=241)
veil = (0.05 - c1.dist).smoothstep(0, 0.05) * fbm(freq=12, octaves=6, gain=0.66, seed=242).smoothstep(0.42, 0.6)
sm   = scatter(count=900, size=0.005, scale=(0.2, 1), softness=0.3, seed=243).height.smoothstep(0.2, 0.6)
deep = fbm(freq=3, octaves=6, gain=0.58, seed=244)
ice  = ramp(deep + 0.25 * (0.5 - clear), [(0.25, "#1f4358"), (0.5, "#2a6480"), (0.75, "#4f94aa")])
wh   = max(max(g.white * 0.92, sm * 0.5), max(c1.depth.smoothstep(0.1, 0.6) * 0.8, veil * 0.35))
grit = fbm(freq=90, octaves=4, gain=0.9, seed=245)
material(relief=0.006, tile_size=1.2, base=surface(albedo=mix(ice, "#e6eff1", wh), roughness=0.05 + 0.12 * veil + 0.2 * c1.depth + 0.03 * grit, height=0.4 + 0.2 * deep - 0.25 * c1.depth + 0.08 * g.top))
