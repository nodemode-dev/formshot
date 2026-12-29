# Textile cone shell, 6 cm across: tiny white tents of every size on golden brown, crowded into bands, fine dark outlines
gold = 0.6         # warmth of the ground
@pixel(units=1, out="tent ink band")
def tents(x, y):
    tent, ink = 0, 0
    a = y + 0.02 * noise(x, y, 0.3, 0.3, 2351)
    b = 0.5 + 0.5 * cos(6.2832 * 2 * a)
    for k in range(4):
        n = 7 + 5 * k
        for g in range(9):
            i, j = floor(x * n) + g % 3 - 1, floor(a * n) + floor(g / 3) - 1
            u, v = i % n, j % n
            s = (0.35 + 0.75 * rnd(u, v, 2352 + 10 * k))
            dx, dy = x * n - i - rnd(u, v, 2353 + 10 * k), a * n - j - rnd(u, v, 2354 + 10 * k)
            t = dy / s + 0.5
            w = 0.42 * s * t + 0.05 * noise(x, y, 0.02, 0.02, 2355)
            here = rnd(u, v, 2356 + 10 * k) < 0.32 + 0.3 * b
            e = min((w - abs(dx)) * 0.8, (1 - t) * s) / n
            if here and t > 0:
                ink = max(ink, smoothstep(e, -0.006, -0.003))
                tent = max(tent, smoothstep(e, 0.0, 0.0025))
    return tent, ink, b
t    = tents()
spir = aniso_noise(scale=(4, 170), octaves=3, gain=0.6, seed=2361)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=2362)
fine = fbm(freq=90, octaves=4, gain=0.8, seed=2363)
line = warp(aniso_noise(scale=(140, 4), octaves=2, gain=0.5, seed=2364), amount=0.03, freq=6, seed=2365).smoothstep(0.55, 0.62)
base = mix("#a8642a", "#dc9c48", 0.5 * soft + 0.4 * spir)
base = mix(grayscale(base) * "#cbb090", base, 0.4 + gold)
base = mix(base, "#5a2f18", line * 0.6)
col  = mix(mix(base, "#4a2716", t.ink * 0.9), mix("#e9dfcf", "#f0eae0", fine), t.tent)
material(relief=0.002, tile_size=0.06, base=surface(albedo=col, roughness=0.12 + 0.1 * spir, height=0.5 * spir + 0.25 * soft))
