# Inlay bandings, 24 cm across: rows of cabinet maker strips, rope, chequer, feather, lozenge and dart, parted by thin lines
vary = 0.5  # how much one piece differs from the next
seams= 0.4  # old dirt and wax in the joints
@pixel(units=24, out="height id uv kind")
def lay(x, y):
    r = floor(y / 4)
    v = y - 4 * r
    if v < 0.35:
        return smoothstep(min(v, 0.35 - v), 0, 0.06), 900 + r, (x / 24, v * 3), 1
    if v < 0.8 or v > 3.55:
        w = abs(v - 0.575)
        return smoothstep(min(abs(v - 0.35), min(abs(v - 0.8), min(abs(v - 3.55), abs(4 - v)))), 0, 0.06), 950 + r, (x / 24, v % 1), 0
    b = (v - 0.8) / 2.75
    a, c, e, k = x, b, 1, 0
    if r < 1:
        a = x / 1.5 + b * 1.4 + 0.25 * sin(6.28319 * b)
        k = floor(a) % 2
        e = min(a % 1, 1 - a % 1)
    elif r < 2:
        c = b * 3
        a = x / 1
        k = (floor(a) + floor(c)) % 2
        e = min(min(a % 1, 1 - a % 1), min(c % 1, 1 - c % 1))
    elif r < 3:
        a = x / 1.6 + abs(b - 0.5) * 2.4
        k = floor(a) % 3
        e = min(min(a % 1, 1 - a % 1), abs(b - 0.5) * 2)
    elif r < 4:
        a = x / 3
        c = abs(a % 1 - 0.5) * 2 + abs(b - 0.5) * 2
        k = 2 * (c < 1) - (c < 0.45)
        e = min(abs(c - 1), abs(c - 0.45))
    elif r < 5:
        a = x / 2
        c = abs(a % 1 - 0.5) * 2
        k = (c < b) * 2
        e = abs(c - b)
    else:
        a = x / 0.75
        k = floor(a) % 4 == 0
        e = min(a % 1, 1 - a % 1)
    return smoothstep(min(e, min(b, 1 - b) * 2), 0, 0.09), 1 + floor(a) % 64 + 100 * r, (b, a % 1), k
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
    a, b, sk = uv[0] * L, uv[1] * W, 7456 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 7456) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 7456))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 7456))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 7456) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 7456) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 7456) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 2 * (0.75 + 0.5 * rnd(me, 7, 7456)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 7456) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 7456), W * (0.1 + 0.8 * rnd(me, 16 + k, 7456)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 7456))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.362 * fine - 0.14 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.21 * fine - 0.5 * pore * 0.35 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=7514).value, tile_random(t.id, seed=3556).value
soft = fbm(freq=3, octaves=7, gain=0.58, seed=7181)
line = w.grain
body = ramp(line, [(0.0, "#cbbfa3"), (0.33, "#dcd2ba"), (0.67, "#e7dfcb"), (1.0, "#eee8d9")])
body = mix(body, ramp(line, [(0.0, "#231d1a"), (0.33, "#2e2723"), (0.67, "#3b332d"), (1.0, "#4a4038")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#713822"), (0.33, "#934f31"), (0.67, "#ae6a43"), (1.0, "#c28559")]), t.kind.threshold(1.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
dirt = (1 - t.height.blur(0.004)).smoothstep(0.02, 0.6) * soft.smoothstep(0.25, 0.6) * seams
body = mix(body, "#33241a", dirt)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0006, tile_size=0.24, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.2 * dirt, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
