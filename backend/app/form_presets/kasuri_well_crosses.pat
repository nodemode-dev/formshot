# Well crib kasuri, 25 cm across: small white crosses and well-frame signs scattered in rows on deep indigo cotton, every mark a little out of place
bleed = 0.5        # how far the dye has run
jit  = aniso_noise(scale=(128, 64), octaves=3, gain=0.8, seed=45) - 0.5
@pixel(units=64, out="k")
def fig(x, y):
    n, m = floor(x / 16), floor(y / 16)
    u, v = x - 16 * n - 8 + 1.6 * bleed * jit(x, y) * 1.6, y - 16 * m - 8 + 2.2 * bleed * jit(x, y)
    if (n + m) % 2 == 0:
        a, b = abs(abs(u) - 2), abs(abs(v) - 2)
        return (a < 0.65 and abs(v) < 5 or b < 0.65 and abs(u) < 5)
    return (abs(u) < 0.75 and abs(v) < 2.7 or abs(v) < 0.75 and abs(u) < 2.7)
f    = fig()
fx   = aniso_noise(scale=(300, 30), octaves=3, gain=0.8, seed=786)
rib  = waves(shape="sine", freq=(0, 64))
grain = fbm(freq=128, octaves=4, gain=1.0, seed=769)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=548)
dye  = mix(mix("#1c2c52", "#2c447a", fx), "#e4e7e6", f.k * 0.93)
material(relief=0.004, tile_size=0.25, base=surface(albedo=dye * (0.72 + 0.3 * fx + 0.14 * rib + 0.12 * grain), roughness=0.84 + 0.1 * grain, height=0.35 * rib + 0.25 * fx + 0.3 * soft + 0.1 * grain))
