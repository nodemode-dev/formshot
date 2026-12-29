# Pavement chalk, 1.2 m across: big rubbed fields of pink, turquoise and yellow chalk with white loops and stars drawn on top, dark asphalt grains showing
rubbed = 0.5       # how washed out it is
k    = aggregate(size=0.007, smallest=0.0016, proud=0.9, seed=1831)
z    = warp(fbm(freq=2, octaves=3, gain=0.4, seed=1832), amount=0.08, freq=3, seed=1833)
fine = fbm(freq=80, octaves=4, gain=0.85, seed=1834)
rub  = aniso_noise(scale=(14, 40), octaves=4, gain=0.6, seed=1835)
@pixel(units=3, out="ln")
def draw_(x, y):
    d = 9
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a, b = i % 3, j % 3
            px, py = x - i - 0.5 - 0.3 * (rnd(a, b, 1836) - 0.5), y - j - 0.5 - 0.3 * (rnd(a, b, 1837) - 0.5)
            r, t = hypot(px, py), atan2(py, px) + 6 * rnd(a, b, 1838)
            c = floor(3 * rnd(a, b, 1839))
            r += 0.015 * noise(x, y, 0.3, 0.3, 1840)
            if c == 0:
                s = t / 6.2832
                q = r * 7 - (s - floor(s))
                if r < 0.42:
                    d = min(d, abs(q - round(q)) / 7)
            elif c == 1:
                f = abs((t / 6.2832 * 5) - floor(t / 6.2832 * 5) - 0.5) * 2
                d = min(d, abs(r - 0.2 - 0.2 * f) * 0.6)
            else:
                d = min(d, abs(r - 0.26 - 0.1 * cos(6 * t)) * 0.8)
                d = min(d, abs(r - 0.09))
    return smoothstep(d, 0.03, 0.012)
ln   = draw_().ln
grip = (k.height * 0.8 + 0.5 * fine + 0.3 * rub - 0.62 - 0.3 * rubbed).smoothstep(0, 0.25)
hue  = ramp(z, [(0, "#4fb0b0"), (0.42, "#e890a8"), (0.5, "#ecc85a"), (0.58, "#7f9ad8")], interpolation="constant")
road = mix("#3a3b3d", "#6a6a68", 0.6 * tile_random(k.id, seed=1841).value + 0.4 * fine)
col  = mix(road, hue, grip * 0.8)
material(relief=0.008, tile_size=1.2, base=surface(albedo=mix(col, "#efece4", ln * (grip + 0.25).clamp() * 0.95), roughness=0.92 - 0.05 * fine, height=k.height + 0.05 * grip))
