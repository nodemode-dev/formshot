# Brushed gloss paint, 40 cm across: short crossing brush strokes and a few runs, thick oil gloss
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=1)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
a    = warp(aniso_noise(scale=(3, 90), octaves=5, gain=0.7, seed=2), amount=0.01, freq=4, octaves=3, seed=3)
b    = warp(aniso_noise(scale=(5, 30), octaves=4, gain=0.6, seed=4), amount=0.02, freq=3, octaves=2, seed=5)
c    = warp(aniso_noise(scale=(80, 4), octaves=5, gain=0.7, seed=12), amount=0.012, freq=4, octaves=3, seed=13)
way  = fbm(freq=5, octaves=2, gain=0.4, seed=14).smoothstep(0.47, 0.53)
@pixel(units=1)
def runs(x, y):
    best = 0
    for k in range(7):
        cx, top, n = rnd(k, 1, 5), rnd(k, 2, 5), 0.12 + 0.3 * rnd(k, 3, 5)
        a, b = abs(x - cx), (y - top) % 1
        a = min(a, 1 - a)
        w = 0.006 + 0.007 * smoothstep(b, n * 0.6, n)
        if b < n + 0.02:
            best = max(best, smoothstep(a, w, w * 0.2) * smoothstep(b, n + 0.02, n) * smoothstep(b, 0, 0.08))
    return best
drop = runs()
col  = mix("#23452f", "#345c41", (0.7 * mix(a, c, way) + 0.3 * b).clamp())
col  = mix(col, col * 0.75, mark)
material(relief=0.006, tile_size=0.4, base=surface(albedo=col, roughness=(0.14 + 0.12 * a + 0.3 * mark).clamp(), height=0.28 * mix(a, c, way) + 0.12 * b + 0.6 * drop))
