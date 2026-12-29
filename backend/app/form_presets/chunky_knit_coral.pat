# Chunky roving knit, 50 cm across: fat unspun strands in giant V stitches, soft halo, coral wool
halo = 0.5         # loose fibre
@pixel(units=6, out="height id grain")
def fat(x, y):
    i = floor(x)
    a = x - i - 0.5
    u = abs(a) * 2
    v = y * 1.0 - 0.7 * u + 0.06 * noise(x, y, 1, 1, 3)
    j = floor(v)
    f = v - j - 0.5
    sgn = 1
    if a < 0:
        sgn = -1
    h = sqrt(max(1 - (f / 0.57) ** 2, 0)) * sqrt(max(1 - ((u - 0.5) / 0.6) ** 2, 0))
    return h, 1 + i + 6 * ((j + 12) % 6), 0.5 + 0.5 * fbm(x * 0.5 + f * 2, f * 5 + sgn * u, 0.25, 0.3, 5)
k    = fat()
r    = tile_random(k.id, seed=2).value
fuzz = fbm(freq=100, octaves=5, gain=0.95, seed=3)
hair = scratches(count=1500, length=(0.03, 0.1), width=0.0009, angle=70, angle_spread=120, curve=0.7, seed=4)
wool = mix("#8f3a2c", "#ee9a7f", 0.45 * k.height + 0.3 * k.grain + 0.2 * fuzz + 0.1 * r) * (0.6 + 0.45 * k.height)
material(relief=0.09, tile_size=0.5, base=surface(albedo=mix(wool, "#f6bfa9", hair * halo * 0.5), roughness=0.95, height=0.85 * k.height + 0.05 * k.grain + 0.03 * fuzz + 0.03 * hair * halo))
