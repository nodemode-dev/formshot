# Double ikat silk, 45 cm across: small stepped flowers in a net of diamonds, warp and weft both dyed before weaving so that every edge is softly pixelled, red, green and ivory
bleed = 0.5        # how far the dye has run
jit  = aniso_noise(scale=(260, 3), octaves=3, gain=0.8, seed=556) - 0.5
jot  = aniso_noise(scale=(3, 260), octaves=3, gain=0.8, seed=877) - 0.5
@pixel(units=80, out="k")
def fig(x, y):
    u, v = floor(x + 1.8 * bleed * jot(x, y)), floor(y + 1.8 * bleed * jit(x, y))
    k = 0
    p, q = abs((u % 20) - 9.5), abs((v % 20) - 9.5)
    m = p + q
    if m > 17:
        k = 2
    if abs(m - 11) < 1.2 or abs(m - 9) < 0.6 and 0:
        k = 1
    if m < 8:
        k = 3
        if max(p, q) < 5 and (min(p, q) < 1.6 or max(p, q) < 3.2):
            k = 1
        if m < 2.1:
            k = 2
    if abs(m - 14) < 1.1 and (u + v) % 4 < 2:
        k = 1
    return k
f    = fig()
fx   = aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=740)
rib  = waves(shape="sine", freq=(0, 64))
grain = fbm(freq=128, octaves=4, gain=1.0, seed=654)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=534)
dye  = ramp(f.k / 3, [(0, "#9c1f2b"), (0.2, "#efe3c6"), (0.5, "#d9a02f"), (0.85, "#1f5244")], interpolation="constant")
material(relief=0.002, tile_size=0.45, base=surface(albedo=dye * (0.72 + 0.3 * fx + 0.14 * rib + 0.12 * grain), roughness=0.42 + 0.2 * fx + 0.1 * grain, height=0.35 * rib + 0.25 * fx + 0.3 * soft + 0.1 * grain))
