# Sesame bun, 10 cm across: egg-washed brown top, pale seeds stuck at every angle, fine wrinkles
seeds_ = 0.5       # number of seeds
@pixel(units=9, out="seed id")
def sesame(x, y):
    best, me = 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 9) % 9, (j + 9) % 9
            if rnd(u, v, 1) < 0.35 + 0.65 * seeds_:
                px, py = x - i - 0.2 - 0.6 * rnd(u, v, 2), y - j - 0.2 - 0.6 * rnd(u, v, 3)
                an = 6.2832 * rnd(u, v, 4)
                a, b = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                wd = 0.14 * (1 - 0.55 * clamp((a + 0.05) / 0.3, 0, 1))
                e = (a / 0.24) ** 2 + (b / wd) ** 2
                if e < 1 and sqrt(1 - e) > best:
                    best, me = sqrt(1 - e), 1 + u + 9 * v
    return best, me
s    = sesame()
r    = tile_random(s.id, seed=5).value
soft = fbm(freq=3, octaves=6, gain=0.55, seed=6)
wrin = fbm(freq=40, octaves=4, gain=0.6, mode="ridged", seed=7)
fine = fbm(freq=100, octaves=3, gain=0.8, seed=8)
on   = s.seed.smoothstep(0.05, 0.25)
near = on.blur(0.008) * (1 - on)
bun  = ramp(0.7 * soft + 0.2 * wrin + 0.15 * fine, [(0.15, "#8a4416"), (0.45, "#b7682a"), (0.8, "#d8954a")])
seed_ = mix("#d9c093", "#f5e7c6", 0.6 * r + 0.4 * fine)
material(relief=0.02, tile_size=0.1, base=surface(albedo=mix(bun * (1 - 0.35 * near), seed_, on), roughness=mix(0.22 + 0.12 * wrin, 0.45, on), height=0.3 * soft + 0.05 * wrin + 0.45 * s.seed))
