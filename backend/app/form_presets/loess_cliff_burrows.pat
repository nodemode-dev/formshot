# Loess cliff with burrows, 2.4 m across: pale yellow dust wall splitting in upright columns, swallow holes and root tubes, dust fans below
@pixel(units=6, out="hole lip run")
def nest(x, y):
    hole, lip, run = 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 6, gy % 6
            dx = x - gx - 0.5 - 0.6 * (rnd(a, b, 43) - 0.5)
            dy = y - gy - 0.5 - 0.6 * (rnd(a, b, 44) - 0.5)
            q, w = rnd(a, b, 45), rnd(a, b, 46)
            t = 0.0 + 6.283 * (rnd(a, b, 47) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 6
            if w > 0.55:
                rad = 0.13 + 0.09 * q
                d = hypot(dx, dy * 1.25) + 0.015 * fbm(x, y, 0.15, 0.15, 41)
                hole = max(hole, smoothstep(d, rad, rad * 0.72))
                lip = max(lip, smoothstep(d, rad * 1.5, rad))
                if dy > 0:
                    run = max(run, smoothstep(abs(dx), rad * 0.8, 0) * smoothstep(dy, 0.75, 0.1))
    return hole, lip, run
f = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=44) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=45) - 0.5)
n    = nest()
split = 0.6        # depth of the upright cracks
w    = worley(scale=9, stretch=3, along="y", bend=0.45, seed=46)
gap  = warp(w.border, by=f, amount=0.05)
col_ = warp(tile_random(w.id, seed=47).value, by=f, amount=0.05)
tube = scatter(count=700, size=0.004, scale=(0.3, 1), softness=0.3, seed=48)
lam  = aniso_noise(scale=(3, 46), octaves=4, gain=0.6, seed=49)
d    = fine_detail(size=0.03, specks=0.25, pits=0.35, seed=50)
wall = palette(colors=[(0, "#c3a26c"), (0.5, "#d1b380"), (0.8, "#b8955f"), (1, "#dcc498")], size=0.2, seed=51) * (0.55 + 0.7 * d.tone + 0.2 * lam)
crk  = (0.07 - gap).smoothstep(0, 0.07)
col  = mix(mix(wall, "#e0cba2", n.run * 0.5), "#6d5433", max(max(crk * 0.6, n.hole * 0.9), tube.height * 0.5))
h    = 0.5 + 0.25 * col_ - 0.4 * split * crk + 0.08 * lam - 0.8 * n.hole + 0.05 * n.lip + 0.06 * n.run
material(relief=0.07, tile_size=2.4, base=surface(albedo=col, roughness=0.95, height=h - 0.08 * tube.height + 0.06 * d.height))
