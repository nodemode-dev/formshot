# Masai giraffe coat, 1.5 m across: jagged vine-leaf patches in dark brown on cream, no two alike
jag = 0.6          # how jagged the leaves are
@pixel(units=5, out="leaf core id")
def leaves(x, y):
    best, nxt, me = 9, 9, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 5, j % 5
        dx, dy = x - i - 0.1 - 0.8 * rnd(u, v, 371), y - j - 0.1 - 0.8 * rnd(u, v, 372)
        th = atan2(dy, dx) + 6 * rnd(u, v, 373)
        n = 6 + floor(4 * rnd(u, v, 374))
        saw = abs(th * n / 6.2832 - floor(th * n / 6.2832) - 0.5) * 2
        r = 0.55 + 0.15 * rnd(u, v, 375) + 0.4 * jag * (saw - 0.5)
        d = hypot(dx, dy) / r
        if d < best:
            best, nxt, me = d, best, 1 + u + 5 * v
        elif d < nxt:
            nxt = d
    e = min(nxt - best, 1.5 - best) + 0.12 * fbm(x, y, 0.15, 0.15, 376, 3)
    return smoothstep(e, 0.13, 0.19), best, me
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=381) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=382) - 0.5))
hair = warp(aniso_noise(scale=(250, 30), octaves=3, gain=0.75, seed=383), by=flow, amount=0.03)
tuft = warp(aniso_noise(scale=(50, 20), octaves=3, gain=0.6, seed=384), by=flow, amount=0.03)

p    = leaves()
r    = tile_random(p.id, seed=387).value
leaf = warp(p.leaf, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.008)
tan  = mix("#d9bd8c", "#efdcb4", tuft)
brown = mix(mix("#5c3216", "#8f5a2b", r), "#4a2712", (1 - p.core).smoothstep(0.1, 0.8) * 0.6)
col  = mix(tan, brown, leaf) * (0.72 + 0.5 * hair)
material(relief=0.003, tile_size=1.5, base=surface(albedo=col, roughness=0.7, height=0.5 * hair + 0.3 * tuft + 0.15 * leaf))
