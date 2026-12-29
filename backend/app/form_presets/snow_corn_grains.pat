# Corn snow, 5 cm across: coarse spring snow, clear rounded ice grains frozen in clusters, wet and glassy, close up
@pixel(units=10, out="height id sx sy")
def ball(x, y):
    height, id, sx, sy = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 10, gy % 10
            dx = x - gx - 0.5 - 0.7 * (rnd(a, b, 44) - 0.5)
            dy = y - gy - 0.5 - 0.7 * (rnd(a, b, 45) - 0.5)
            q, w = rnd(a, b, 46), rnd(a, b, 47)
            t = 0.0 + 6.283 * (rnd(a, b, 48) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 10
            for m in range(2):
                R = 0.34 + 0.24 * rnd(a + 11 * m, b, 41)
                ox, oy = dx + 0.5 * m, dy + 0.45 * m * (1 if q > 0.5 else -1)
                e = hypot(ox, oy * (0.9 + 0.2 * w)) * (1 + 0.05 * noise(x, y, 0.3, 0.3, 42)) / R
                if e < 1:
                    z = R * sqrt(1 - e * e) * 1.3 + 0.36 * rnd(a, b + 11 * m, 43)
                    if z > height:
                        height, id, sx, sy = z, me + 100 * m, ox / R, oy / R
    return height, id, sx, sy
wet  = 0.6         # melt water between the grains
p    = ball()
r, k = tile_random(p.id, seed=52).value, tile_random(p.id, seed=53).value
inn  = fbm(freq=40, octaves=4, gain=0.7, seed=54)
bub  = scatter(count=1600, size=0.003, scale=(0.3, 1), softness=0.5, seed=55).height
glow = (0.75 - abs(p.sx - 0.2 + 0.2 * r) - abs(p.sy + 0.2)).smoothstep(-0.2, 0.5)
col  = ramp(p.height, [(0, "#6f95ad"), (0.35, "#a6c3d2"), (0.7, "#d5e2e8"), (1, "#eef0ef")])
col  = mix(col, "#8fb0c4", (k - 0.4).clamp() * glow * 0.8)
col  = mix(col, "#f0f0ee", max(bub * 0.5, (inn - 0.62).smoothstep(0, 0.1) * 0.6))
material(relief=0.075, tile_size=0.05, base=surface(albedo=col, roughness=0.28 - 0.2 * wet + 0.1 * inn, height=p.height + 0.004 * inn))
