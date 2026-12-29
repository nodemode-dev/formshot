# Bubble coral, 15 cm across: grape-like pearly bladders squeezed together, faint white streaks, water-clear shine
green = 0.4        # green tint
@pixel(units=8, out="height id v u")
def grapes(x, y):
    best, me, vv, uu = 0, 0, 0, 0
    for p in range(2):
        for g in range(9):
            i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
            u, v = i % 8, j % 8
            dx, dy = x - i - 0.5 * p - 0.25 - 0.4 * (rnd(u, v, 2151 + 7 * p) - 0.5), y - j - 0.5 * p - 0.25 - 0.4 * (rnd(u, v, 2152 + 7 * p) - 0.5)
            th = 6.2832 * rnd(u, v, 2153 + 7 * p)
            l, a = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
            s = 0.44 + 0.22 * rnd(u, v, 2154 + 7 * p)
            d = (l / (s * 1.12)) ** 2 + (a / (s * 0.9)) ** 2
            if d < 1:
                z = 0.6 * s / 0.6 * sqrt(1 - d) + 0.3 * rnd(u, v, 2155 + 7 * p)
                if z > best:
                    best, me, vv, uu = z, 1 + u + 8 * v + 64 * p, a / s, l / s
    return best, me, vv, uu
b    = grapes()
r    = tile_random(b.id, seed=2161).value
soft = fbm(freq=5, octaves=5, gain=0.55, seed=2162)
vein = warp(aniso_noise(scale=(26, 26), octaves=3, gain=0.6, seed=2163), amount=0.04, freq=4, seed=2164)
lit  = b.height.smoothstep(0.2, 0.85)
pearl = ramp(0.7 * lit + 0.2 * r + 0.1 * soft, [(0.05, "#5a6a5e"), (0.35, "#a3b09c"), (0.65, "#d8dacb"), (0.95, "#efeee6")])
col  = mix(pearl, pearl * "#a9d8a0", green * (0.5 + 0.5 * r))
col  = mix(col, "#f0eee8", vein.smoothstep(0.6, 0.72) * 0.45 * lit)
material(relief=0.12, tile_size=0.15, base=surface(albedo=col, roughness=0.13 + 0.08 * soft, height=b.height))
