# Weft ikat, 50 cm across: bands of keys, stepped triangles and crosses that blur sideways, brown, rust and undyed cotton
bleed = 0.5        # how far the dye has run
jit  = aniso_noise(scale=(3, 240), octaves=3, gain=0.8, seed=208) - 0.5
@pixel(units=48, out="k")
def fig(x, y):
    u = x + 3.2 * bleed * jit(x, y)
    j = floor(y)
    b = j % 24
    k = 0
    p = abs((u % 12) - 6)
    if b < 9:
        k = 2 * (p < 5.6 - floor(abs(b - 4) / 1) * 1.2)
        if p < 2 - 0.5 * abs(b - 4):
            k = 0
    elif b == 10 or b == 22:
        k = 1
    elif b > 11 and b < 21:
        c = b - 16
        q = (u + 6 * (floor(j / 24) % 2)) % 8 - 4
        k = 1
        if abs(q) < 1.2 or abs(c) < 1.2 and abs(q) < 3:
            k = 0
        if abs(abs(q) - 2.4) < 0.7 and abs(abs(c) - 2.6) < 1:
            k = 2
    return k
f    = fig()
fx   = aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=586)
rib  = waves(shape="sine", freq=(0, 64))
grain = fbm(freq=128, octaves=4, gain=1.0, seed=414)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=504)
dye  = ramp(f.k / 2, [(0, "#e3d5b8"), (0.25, "#a4532c"), (0.75, "#4a2c20")], interpolation="constant")
material(relief=0.003, tile_size=0.5, base=surface(albedo=dye * (0.72 + 0.3 * fx + 0.14 * rib + 0.12 * grain), roughness=0.82 + 0.1 * grain, height=0.35 * rib + 0.25 * fx + 0.3 * soft + 0.1 * grain))
