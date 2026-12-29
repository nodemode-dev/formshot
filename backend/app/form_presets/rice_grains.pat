# Boiled rice, 6 cm across: long pearly grains lying across each other, damp highlights
@pixel(units=16, out="height id side")
def grains(x, y):
    best, me, sd = 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 16) % 16, (j + 16) % 16
            for k in range(2):
                q = 10 * k
                px, py = x - i - rnd(u, v, 1 + q), y - j - rnd(u, v, 2 + q)
                an = 6.2832 * rnd(u, v, 3 + q)
                a, b = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                b += 0.08 * a * a
                e = (abs(a) / 1.05) ** 2.6 + (b / 0.3) ** 2
                if e < 1:
                    h = 0.6 * rnd(u, v, 4 + q) + 0.4 * sqrt(1 - e)
                    if h > best:
                        best, me, sd = h, 1 + u + 16 * v + 256 * k, b
    return best, me, sd
g    = grains()
damp = 0.5         # moisture
r    = tile_random(g.id, seed=1).value
soft = fbm(freq=30, octaves=4, gain=0.6, seed=2)
col  = mix("#cfc8b6", "#f7f3e8", 0.55 * g.height + 0.25 * r + 0.2 * soft)
material(relief=0.055, tile_size=0.06, base=surface(albedo=mix(col, "#a59b84", g.height.smoothstep(0.35, 0.05) * 0.6), roughness=0.42 - 0.26 * damp + 0.12 * soft, height=g.height + 0.01 * soft))
