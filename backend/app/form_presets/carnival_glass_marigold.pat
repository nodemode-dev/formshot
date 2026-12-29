# Carnival glass, 30 cm across: moulded sunflower whorls and beads under an iridescent metal lustre, marigold turning violet and green
lustre = 0.6       # strength of the rainbow lustre
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def mould(x, y):
    q = 637
    ys = y * 3
    j = floor(ys)
    xs = x * 3
    i = floor(xs)
    u, v = i % 3, j % 3
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    d, an = hypot(a, b), atan2(b, a)
    sw = an * 12 / 6.2832 + d * 1.6 * (1 if (u + v) % 2 > 0.5 else -1)
    f = fract(sw) - 0.5
    if d < 0.44:
        h = 0.3 + 0.45 * sqrt(max(1 - (f / 0.5) ** 2, 0)) * smoothstep(d, 0.03, 0.14) * smoothstep(d, 0.44, 0.38)
        if d < 0.1:
            h = 0.5 + 0.35 * sqrt(1 - (d / 0.1) ** 2)
        m = an * 28 / 6.2832
        bd = hypot((fract(m) - 0.5) * 6.2832 * 0.44 / 28, d - 0.41) / 0.036
        if bd < 1:
            h = 0.35 + 0.35 * sqrt(1 - bd * bd)
    else:
        c, e = 0.5 - abs(a), 0.5 - abs(b)
        r = hypot(c, e)
        an3 = atan2(e, c)
        h = 0.3 + 0.32 * smoothstep(abs(r - 0.13 - 0.05 * abs(cos(an3 * 2))), 0.03, 0.0) + 0.3 * smoothstep(r, 0.07, 0.03)
    t = d
    return h, (1 + u + 3 * v) * (h > 0), a, b, t
p    = mould()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=646)
flow = warp(fbm(freq=4, octaves=4, gain=0.5, seed=654), amount=0.12, freq=3, octaves=3, seed=665)
band = fract(1.6 * flow + 0.7 * p.height + 0.8 * p.t)
irid = ramp(band, [(0, "#e8a13a"), (0.2, "#e2683a"), (0.38, "#c04a86"), (0.55, "#6a5cb8"), (0.7, "#3a93a8"), (0.85, "#8fb55a"), (1, "#e8a13a")])
material(relief=0.02, tile_size=0.3, base=surface(albedo=mix(mix("#b9651a", "#eba447", 0.6 * p.height + 0.4 * soft), irid, lustre * 0.75),
    roughness=0.12 + 0.08 * soft, height=(p.height + 0.01 * soft) * (0.4 + 1.2 * depth), metallic=0.0))
