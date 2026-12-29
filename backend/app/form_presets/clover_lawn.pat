# Clover, 40 cm across: round leaflets in threes with a pale band, a few white flower heads
flowers = 0.4      # flower heads
@pixel(units=14, out="h id band")
def clover(x, y):
    best, me, bb = -1, 0, 0
    for lay in range(2):
        for m in range(3):
            for n in range(3):
                i, j = floor(x) + m - 1, floor(y) + n - 1
                a, b = (i + 14) % 14, (j + 14) % 14
                cx, cy = i + 0.5 + 0.5 * lay + 0.5 * (rnd(a, b, 1 + 9 * lay) - 0.5), j + 0.5 + 0.5 * lay + 0.5 * (rnd(a, b, 2 + 9 * lay) - 0.5)
                t0 = 6.2832 * rnd(a, b, 3 + 9 * lay)
                z = 0.5 * rnd(a, b, 4 + 9 * lay) + 0.25 * lay
                for k in range(3):
                    t = t0 + k * 2.0944
                    dx, dy = x - cx - 0.27 * cos(t), y - cy - 0.27 * sin(t)
                    u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
                    r = hypot(u, v)
                    if r < 0.27 and z > best:
                        best, me, bb = z, 1 + a + 14 * b + 196 * lay + 400 * k, smoothstep(abs(r - 0.15 + 0.1 * (u < 0)), 0.045, 0.01) * (u > -0.1)
    return best, me, bb
c    = clover()
r    = tile_random(c.id, seed=1).value
soft = fbm(freq=30, octaves=5, gain=0.7, seed=2)
on   = c.h.smoothstep(-0.05, 0)
leaf = mix("#2f5a24", "#5f8f3f", 0.6 * r + 0.4 * soft)
leaf = mix(leaf, "#a9c48a", c.band * 0.7)
f    = scatter(count=int(26 * flowers) + 1, size=0.05, scale=(0.6, 1), softness=1, rough=0.5, seed=3)
puff = worley(scale=110, bend=0.5, seed=4).f1
top  = f.height.smoothstep(0.02, 0.1)
col  = mix(mix("#1f2a16", leaf, on), mix("#cfcdbb", "#eceadd", puff), top)
material(relief=0.03, tile_size=0.4, base=surface(albedo=col * (0.75 + 0.35 * on * c.h.clamp()), roughness=0.62 + 0.15 * soft, height=mix(0.1 + 0.6 * on * c.h.clamp() + 0.04 * soft, 0.8 + 0.2 * f.height, top)))
