# Knotted wool rug, 1.2 m across: thin brown lattice on cream wool
worn  = 0.35       # pile worn thin
@pixel(units=96, out="color height id")
def knots(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    d1, d2 = (i + j) % 32, (i - j + 96) % 32
    c = "#ded2b8"
    if d1 < 2 or d2 < 2:
        c = "#4a382b"
    if abs(d1 - 17) < 2 and abs(d2 - 17) < 2:
        c = "#4a382b"
    return c, sqrt(max(1 - 3 * (a * a + b * b), 0)), 1 + i + 96 * j
k    = knots()
r    = tile_random(k.id, seed=1).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
abra = aniso_noise(scale=(3, 28), octaves=4, gain=0.6, seed=3)
soft = fbm(freq=4, octaves=8, gain=0.66, seed=4)
bare = (soft - 0.8 + 0.45 * worn).smoothstep(0, 0.12)
wool = k.color * (0.55 + 0.2 * k.height + 0.4 * fuzz + 0.18 * r + 0.2 * (abra - 0.5))
material(relief=0.01, tile_size=1.2, base=surface(albedo=mix(wool, "#a3937a" * (0.6 + 0.6 * fuzz), bare * 0.6), roughness=0.94, height=(0.6 * k.height + 0.25 * r) * (1 - 0.6 * bare) + 0.12 * fuzz))
