# Scallop fan parquet, 1.5 m across: fans of radiating wedge staves overlapping row on row like shells
vary = 0.5  # how much one piece differs from the next
sun  = 0.35  # bleached by the sun
@pixel(units=4, out="height id uv kind")
def lay(x, y):
    for m in range(4):
        j = floor(y * 2) + 2 - m
        s = 0.5 * (j % 2)
        i = round(x - s)
        u, v = x - s - i, j / 2 - y
        r = hypot(u, v)
        if r < 0.5:
            a = atan2(v, u) / 3.14159 * 9
            n = floor(a)
            f = a - n
            me = 1 + 40 * (i % 4 + 4 * (j % 8))
            if r < 0.14:
                return smoothstep(0.14 - r, 0.004, 0.014), me, (u * 3 + 0.5, v * 3 + 0.5), 1
            if r > 0.45:
                return smoothstep(min(0.5 - r, r - 0.45), 0.003, 0.012), me + 1, (a / 9, (r - 0.45) * 20), 1
            e = min(min(f, 1 - f) * r * 0.349, min(0.45 - r, r - 0.14))
            return smoothstep(e, 0.003, 0.012), me + 11 + n, ((r - 0.14) / 0.31, f), 0
    return 0, 0, (0.5, 0.5), 0
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 0.08, 0.03
    a, b, sk = uv[0] * L, uv[1] * W, 2998 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2998) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2998))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2998))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2998) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2998) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2998) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 2998)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2998) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 2998), W * (0.1 + 0.8 * rnd(me, 16 + k, 2998)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2998))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=7788).value, tile_random(t.id, seed=946).value
line = w.grain
body = ramp(line, [(0.0, "#6e4a28"), (0.33, "#93683a"), (0.67, "#b0844f"), (1.0, "#c59f6b")])
body = mix(body, ramp(line, [(0.0, "#2f1712"), (0.33, "#4f281c"), (0.67, "#6d3b28"), (1.0, "#875239")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
pale = fbm(freq=2, octaves=5, gain=0.55, seed=6834).smoothstep(0.35, 0.65) * sun
body = mix(body, mix("#b9a98f", "#d6cab4", line), pale * 0.7)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.36 + 0.14 * (1 - line) + 0.15 * pale, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
