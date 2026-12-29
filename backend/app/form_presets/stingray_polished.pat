# Polished stingray leather, 12 cm across: tiny pearls ground flat and glossy in black, a white diamond eye and line of large pearls down the back
polish = 0.8       # polish
@pixel(units=40, out="bead id e")
def pearls(x, y):
    dbest, two, me = 99, 99, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 40, j % 40
        px, py = i + 0.5 + 0.55 * (rnd(u, v, 2751) - 0.5), j + 0.5 + 0.55 * (rnd(u, v, 2752) - 0.5)
        mx = px - 40 * floor(px / 40) - 20
        my = py - 40 * floor(py / 40) - 20
        eye = exp(-((mx / 3.2) ** 2 + (my / 8) ** 2))
        ray_ = exp(-((mx / 1.6) ** 2)) * (rnd(u, v, 2753) > 0.3)
        w = 0.5 * rnd(u, v, 2754) + 1.7 * max(eye * (rnd(u, v, 2755) > 0.35), 0.75 * ray_)
        d = (x - px) ** 2 + (y - py) ** 2 - w
        if d < dbest:
            dbest, two, me = d, dbest, 1 + u + 40 * v
        elif d < two:
            two = d
    return smoothstep(two - dbest, 0.1, 0.55), me, two - dbest
@pixel(units=1, out="big")
def spine(x, y):
    a, b = abs(x - 0.5), abs(y - 0.5)
    return max(smoothstep(a / 0.09 + b / 0.24, 1.05, 0.8), smoothstep(a, 0.032, 0.018))
s    = pearls()
r    = tile_random(s.id, seed=2761).value
fine = fbm(freq=80, octaves=4, gain=0.8, seed=2762)
white = (spine() + 0.35 * (r - 0.5)).smoothstep(0.45, 0.6)
black = mix("#2a2a2e", "#4a4a50", 0.7 * r + 0.3 * fine)
bead = mix(black, mix("#cfccc0", "#f0ede2", r), white)
col  = mix("#8f8c84", bead, s.bead.smoothstep(0.1, 0.5))
material(relief=0.006, tile_size=0.12, base=surface(albedo=col, roughness=0.6 - 0.5 * polish * s.bead + 0.05 * fine, height=s.bead * (0.85 + 0.15 * r)))
