# Compass rose floor medallion, 1.6 m across: an eight-pointed rose of split dark and pale rays in a ring, set in oak boards
wear = 0.35  # where feet have worn it pale
gloss= 0.4  # polish
@pixel(units=1, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.036) % 1, (y + 0.036) % 1
    u, v = x - 0.5, y - 0.5
    r = hypot(u, v)
    for m in range(2):
        a = atan2(v, u) / 1.570796 + 4 + 0.5 * m
        s = round(a)
        f = (a - s) * 1.570796
        p, q = r * cos(f), r * sin(f)
        R = 0.44 - 0.12 * m
        c = R - abs(q) * (3.1 - 0.5 * m)
        if p < c:
            e = min((c - p) * 0.33, abs(q))
            if m > 0.5:
                g = atan2(v, u) / 1.570796 + 4
                g = (g - round(g)) * 1.570796
                e = min(e, (r * cos(g) - 0.44 + abs(r * sin(g)) * 3.1) * 0.33)
            return smoothstep(e, 0.0006, 0.003), 1 + s % 4 + 4 * (q > 0) + 8 * m, (p / 0.5, q * 5 + 0.5), 1 + (q > 0)
    if r > 0.4 and r < 0.43 or r < 0.36 and r > 0.348:
        a = atan2(v, u) / 0.785398 + 4
        return smoothstep(min(min(abs(r - 0.4), abs(r - 0.43)), min(abs(r - 0.36), abs(r - 0.348))), 0.0006, 0.003), 30 + floor(a), (a % 1, r * 30 % 1), 1
    w = y * 14
    n = floor(w)
    z = x + 0.37 * (n % 3)
    m = floor(z)
    e = min(min(w - n, n + 1 - w) / 14, min(min(z - m, m + 1 - z), min(abs(r - 0.4), abs(r - 0.43))))
    return smoothstep(min(e, min(abs(r - 0.36), abs(r - 0.348))), 0.0006, 0.003), 50 + n, (z - m, w - n), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 2782 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2782) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2782))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2782))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2782) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2782) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2782) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 2782)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2782) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 2782), W * (0.1 + 0.8 * rnd(me, 16 + k, 2782)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2782))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=2308).value, tile_random(t.id, seed=5834).value
soft = fbm(freq=5, octaves=6, gain=0.66, seed=5311)
line = w.grain
body = ramp(line, [(0.0, "#7a5230"), (0.33, "#a37344"), (0.67, "#bf925c"), (1.0, "#d2ad79")])
body = mix(body, ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#bd9a6c"), (0.33, "#d3b387"), (0.67, "#e2c8a0"), (1.0, "#ecd9b8")]), t.kind.threshold(1.5))
body = body * (1 + 0.45 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
walk = soft.smoothstep(0.42, 0.72) * wear
body = mix(body, body * 0.6 + 0.22, walk * 0.6)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.6, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line) + 0.28 * walk) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
