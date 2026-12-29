# Risograph print, 30 cm across: arches and suns shaded by coarse ink grain in fluorescent pink and blue on ivory, slipped colours, roller marks
slip = 0.5         # slipped colours
@pixel(units=4, out="p b")
def shapes(x, y):
    x, y = x + 0.5, y + 0.5
    i, j = floor(x), floor(y)
    a, b = i % 4, j % 4
    px, py = x - i, y - j
    k = floor(4 * rnd(a, b, 2031))
    if rnd(a, b, 2032) > 0.5:
        px = 1 - px
    if rnd(a, b, 2033) > 0.5:
        py = 1 - py
    pk, bl = 0, 0
    r = hypot(px, py)
    if k == 0:
        q = r * 4
        pk = (r < 1) * (floor(q) % 2 == 0) * (0.35 + 0.65 * r)
        bl = (r < 1) * (floor(q) % 2 == 1) * (1.1 - r)
    elif k == 1:
        c = hypot(px - 0.5, py - 0.5)
        pk = (c < 0.4) * (0.2 + 0.9 * py)
        bl = (c > 0.4) * (0.75 - 0.6 * py)
    elif k == 2:
        bl = (px + py < 1) * (0.25 + 0.75 * px)
        pk = (px + py > 1) * (0.9 - 0.7 * py)
    else:
        q = py * 6
        s = (q - floor(q)) < 0.5
        pk = s * (0.3 + 0.6 * px)
        bl = (hypot(px - 0.5, py) < 0.45) * (0.9 - 0.7 * py)
    return pk, bl
s    = shapes()
g1   = white_noise(cells=420, seed=2034)
g2   = white_noise(cells=420, seed=2035)
tooth = fbm(freq=70, octaves=4, gain=0.8, seed=2036)
roll = aniso_noise(scale=(4, 60), octaves=4, gain=0.6, seed=2037)
pk   = (s.p.offset(shift=(0.008 * slip, -0.005 * slip)) * 1.08 - g1 + 0.35 * (roll - 0.5)).smoothstep(0, 0.12)
bl   = (s.b.offset(shift=(-0.006 * slip, 0.006 * slip)) * 1.08 - g2 + 0.35 * (roll - 0.5)).smoothstep(0, 0.12)
paper = mix("#e9e3d2", "#f0ebdd", tooth)
material(relief=0.0006, tile_size=0.3, base=surface(albedo=paper * mix("#ffffff", "#f0607c", pk * 0.95) * mix("#ffffff", "#3f7ac8", bl * 0.95) + 0.012, roughness=0.84 - 0.12 * max(pk, bl), height=0.5 * tooth + 0.1 * (pk + bl)))
