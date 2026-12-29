# Octagon wheel parquet, 1.6 m across: octagons ringed by eight mitred boards round a boarded middle, small diamonds between
vary = 0.5  # how much one piece differs from the next
wear = 0.35  # where feet have worn it pale
@pixel(units=4, out="height id uv kind")
def lay(x, y):
    i, j = floor(x), floor(y)
    u, v = x - i - 0.5, y - j - 0.5
    me = 1 + 20 * (i + 4 * j)
    d = (abs(u) + abs(v)) * 0.70711
    big = max(max(abs(u), abs(v)), d)
    if d > 0.5:
        i, j = round(x), round(y)
        u, v = (x - i + y - j) * 0.70711, (x - i - y + j) * 0.70711
        return smoothstep(d - 0.5, 0.003, 0.014), 1 + 15 + 20 * (i % 4 + 4 * (j % 4)), (u / 0.414 + 0.5, v / 0.414 + 0.5), 2
    if big < 0.3:
        n = floor(v / 0.2 + 1.5)
        f = v / 0.2 + 1.5 - n
        return smoothstep(min(0.3 - big, min(f, 1 - f) * 0.2), 0.003, 0.014), me + 9 + n, (u / 0.6 + 0.5, f), 1
    a = atan2(v, u) / 0.785398 + 8.5
    s = floor(a)
    f = (a - s - 0.5) * 0.785398
    r = hypot(u, v)
    return smoothstep(min(min(0.5 - big, big - 0.3), r * sin(0.3927 - abs(f))), 0.003, 0.014), me + s % 8, (r * sin(f) / 0.414 + 0.5, (big - 0.3) * 5), 0
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    dx, dy = texel, texel
    if t.id(x + dx, y) != me:
        dx = -dx
    if t.id(x, y + dy) != me:
        dy = -dy
    p, q = t.uv(x + dx, y), t.uv(x, y + dy)
    p, q = p - uv, q - uv
    p, q = p - round(p), q - round(q)
    L = 2 ** (round(-2.8854 * log(max(hypot(p[0] / dx, q[0] / dy), 0.02))) / 2)
    W = 2 ** (round(-2.8854 * log(max(hypot(p[1] / dx, q[1] / dy), 0.02))) / 2)
    a, b, sk = uv[0] * L, uv[1] * W, 1072 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1072) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1072))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1072))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1072) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1072) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1072) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 1072)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1072) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 1072), W * (0.1 + 0.8 * rnd(me, 16 + k, 1072)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1072))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=8530).value, tile_random(t.id, seed=5684).value
soft = fbm(freq=3, octaves=7, gain=0.62, seed=2173)
line = w.grain
body = ramp(line, [(0.0, "#7a5230"), (0.33, "#a37344"), (0.67, "#bf925c"), (1.0, "#d2ad79")])
body = mix(body, ramp(line, [(0.0, "#5a402c"), (0.33, "#7b5a40"), (0.67, "#977353"), (1.0, "#b18e6b")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#2a201b"), (0.33, "#3a2d25"), (0.67, "#4b3b30"), (1.0, "#5e4b3d")]), t.kind.threshold(1.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
walk = soft.smoothstep(0.42, 0.72) * wear
body = mix(body, body * 0.6 + 0.22, walk * 0.6)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.6, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.36 + 0.14 * (1 - line) + 0.28 * walk, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
