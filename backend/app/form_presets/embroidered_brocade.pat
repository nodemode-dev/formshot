# Brocade, 40 cm across: gold flowers and leaves floated on a burgundy satin ground, bound by fine diagonal stitches
shine = 0.6        # brightness of the gold thread
@pixel(units=2, out="gold edge flow")
def flower(x, y):
    g, e, f = 0, 9, 0
    for k in range(2):
        px, py = x - 0.5 - k, y - 0.5
        py -= k
        px -= 2 * round(px / 2)
        py -= 2 * round(py / 2)
        r, a = hypot(px, py), atan2(py, px)
        for d in ((0.33 + 0.085 * cos(8 * a)) - r, 0.035 - abs(r - 0.42 - 0.03 * cos(16 * a))):
            if d > g:
                g, f = d, a / 6.2832
        core = r - 0.1
        if abs(core) < 0.02:
            g = 0
        qx, qy = 1 - abs(px), abs(py)
        for s in (0, 1):
            ux, uy = px - 0.5, py - 0.5 + s
            ca, sa = 0.7071, 0.7071 * (1 - 2 * s)
            lx, ly = ux * ca + uy * sa, uy * ca - ux * sa
            leaf = 0.13 * (1 - (lx / 0.27) ** 2) - abs(ly)
            if abs(lx) < 0.27 and leaf > g and abs(ly) > 0.008:
                g, f = leaf, 0.125
    return smoothstep(g, 0.0, 0.012), smoothstep(g, 0, 0.05), f
b    = repeat(flower().gold, count=2)
lift = repeat(flower().edge, count=2)
twill = waves(shape="sine", freq=(64, 64))
fine = waves(shape="sine", freq=(-64, 32))
yarn = aniso_noise(scale=(256, 30), octaves=3, gain=0.7, seed=2)
soft = fbm(freq=3, octaves=5, seed=3)
ground = mix("#4a0f1c", "#7f2233", 0.5 * yarn + 0.25 * fine + 0.25 * soft)
thread = mix("#8a6424", "#e6c678", (0.55 * twill + 0.45 * yarn) * (0.5 + 0.8 * shine).clamp())
material(relief=0.0035, tile_size=0.4, base=surface(albedo=mix(ground, thread, b), roughness=mix(0.42 + 0.1 * yarn, 0.34 + 0.16 * twill, b), height=0.25 + 0.5 * lift + 0.1 * twill * b + 0.06 * yarn))
