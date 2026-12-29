# Ski tracks in powder, 12 m across: linked round turns of several skiers crossing down a smooth white slope, sprayed snow on the outside
deep = 0.5         # how deep the skis sank
@pixel(units=8, out="cut spray")
def turns(x, y):
    cut, sp = 0, 0
    for k in range(5):
        n = 2 + floor(1.99 * rnd(k, 1, 211))
        A = 0.45 + 0.35 * rnd(k, 2, 211)
        ph = 6.28318 * (n * y / 8 + rnd(k, 3, 211))
        c = x - 8 * (k + 0.5 + 0.7 * (rnd(k, 4, 211) - 0.5)) / 5 - A * sin(ph) - 0.12 * noise(x * 0 + 1, y, 2, 2, 212 + k)
        c -= 8 * round(c / 8)
        c /= sqrt(1 + (A * n * 0.7854 * cos(ph)) ** 2)
        if abs(c) < 0.6:
            sep = 0.06 + 0.05 * abs(cos(ph))
            g = min(abs(c - sep), abs(c + sep))
            cut = max(cut, smoothstep(g, 0.05, 0.022) * (0.7 + 0.3 * abs(sin(ph))))
            cut = max(cut, 0.45 * smoothstep(abs(c), sep, sep * 0.7) * abs(sin(ph)))
            out_ = c * sign(sin(ph))
            sp = max(sp, abs(sin(ph)) * smoothstep(out_, 0.08, 0.14) * smoothstep(out_, 0.5, 0.12))
    return cut, sp
t    = turns()
soft = fbm(freq=2, octaves=5, gain=0.45, seed=218)
fine = fbm(freq=128, octaves=5, gain=1.0, seed=219)
lump = fbm(freq=36, octaves=5, gain=0.7, seed=220)
spr  = t.spray * (1 - t.cut)
h    = 0.5 + 0.4 * soft - (0.2 + 0.55 * deep) * t.cut + 0.24 * spr * (0.4 + lump) + 0.015 * fine
col  = mix(mix("#dfe7ec", "#f0f0ee", 0.6 * fine + 0.4 * soft), "#a7bed3", t.cut * 0.6)
material(relief=0.028, tile_size=12, base=surface(albedo=mix(col, "#f0f0ee", spr * lump * 0.5), roughness=0.7 + 0.1 * fine, height=h))
