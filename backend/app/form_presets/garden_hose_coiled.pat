# Garden hose, coiled, 50 cm across: green hose laid in tight rounds with a yellow stripe, braided thread under clear skin, mud
mud  = 0.3         # dried mud
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def coil(x, y):
    q = 352
    ys = y * 2 + 0.37
    j = floor(ys)
    xs = x * 2 + 0.37
    i = floor(xs)
    u, v = i % 2, j % 2
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    q1 = rnd(u, v, q + 1)
    d, an = hypot(a, b), atan2(b, a)
    sq = (abs(a) ** 5 + abs(b) ** 5) ** 0.2
    r = mix(d, sq, smoothstep(d, 0.2, 0.45))
    l = r * 15 - 0.4 + 0.12 * sin(an * 2 + 6 * q1)
    n = floor(l)
    f = l - n - 0.5
    ar = an * (n + 1.4) * 1.0
    if n > 0:
        c = sqrt(max(1 - (f / 0.5) ** 2, 0))
        h = 0.12 + 0.62 * c + 0.12 * sin(an * 2 + n * 2.1 + 5 * q1)
        ps = asin(clamp(f * 2, -1, 1))
        m = round(26 * r * 2) * 2
        t = 0.5 + 0.5 * cos(ps * 5 + an * m) * cos(ps * 5 - an * m)
        s = smoothstep(abs(ps - 1.1 * sin(an + n + 6 * q1)), 0.2, 0.14)
    return h, (1 + u + 2 * v) * (h > 0), a, b, t, s
p    = coil()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=361)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=369)
dirt = (0.6 * soft + 0.4 * fine - 0.72 + 0.35 * mud).smoothstep(0, 0.14)
col  = mix(mix("#2c6b35", "#5fa45a", 0.45 * p.t + 0.3 * p.height + 0.2 * soft), "#e3c53c", p.s * 0.9)
material(relief=0.05, tile_size=0.5, base=surface(albedo=(mix(mix(col, "#7d6547", dirt * 0.8), "#1f2a1c", p.height.smoothstep(0.24, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=380).value),
    roughness=0.26 + 0.12 * p.t + 0.5 * dirt, height=(p.height + 0.012 * p.t + 0.015 * dirt) * (0.4 + 1.2 * depth)))
