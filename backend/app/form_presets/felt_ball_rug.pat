# Felt ball rug, 40 cm across: hundreds of small rolled wool balls strung tightly together, confetti colours, nursery pebble rug
bright = 0.6       # share of coloured balls
@pixel(units=16, out="height id")
def balls(x, y):
    best, me = 0, 0
    for m in range(3):
        for n in range(3):
            j = floor(y * 1.125) + n - 1
            v = j % 18
            i = floor(x - 0.5 * (j % 2)) + m - 1
            u = i % 16
            dx = x - i - 0.5 * (j % 2) - 0.5 - 0.12 * (rnd(u, v, 431) - 0.5)
            dy = y - (j + 0.5 + 0.12 * (rnd(u, v, 432) - 0.5)) / 1.125
            r = 0.53 + 0.05 * rnd(u, v, 433)
            q = 1 - (dx * dx + dy * dy) / (r * r)
            if q > 0 and sqrt(q) * r > best:
                best, me = sqrt(q) * r, 1 + u + 16 * v
    return best * 1.8, me
b    = balls()
r, s = tile_random(b.id, seed=434).value, tile_random(b.id, seed=435).value
mat_ = fbm(freq=30, octaves=6, gain=0.8, seed=436)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=437)
h1   = scratches(count=2200, length=(0.02, 0.09), width=0.0008, angle_spread=180, curve=1.0, seed=438)
h2   = scratches(count=1800, length=(0.02, 0.1), width=0.0008, angle_spread=180, curve=1.0, seed=439)
hue  = ramp(r, [(0, "#d2584f"), (0.14, "#e8a13e"), (0.28, "#f0d27a"), (0.42, "#7db08a"), (0.56, "#4f93a8"), (0.7, "#6a6aa8"), (0.85, "#d583a6"), (1, "#a8455f")])
wool = mix("#dcd6ca" * (0.75 + 0.3 * r), hue, (bright - s).smoothstep(0, 0.02)) * (0.35 + 0.5 * b.height + 0.3 * fuzz + 0.12 * mat_)
material(relief=0.035, tile_size=0.4, base=surface(albedo=mix(mix(wool, "#e9e4da", h1 * 0.25), wool * 0.6, h2 * 0.25), roughness=0.95, height=0.88 * b.height + 0.06 * mat_ + 0.04 * fuzz + 0.02 * h1))
