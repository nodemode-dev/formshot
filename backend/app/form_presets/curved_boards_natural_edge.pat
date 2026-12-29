# Natural edge curved floorboards, 2.2 m across: wide boards sawn along the bend of the tree, every seam a different slow curve
wear = 0.35  # where feet have worn it pale
grain= 0.6  # contrast of the grain
@helper
def seam_at(x, n):
    return n + 0.3 * noise(x, 0, 4, 99, 300 + n % 7) + 0.12 * noise(x, 0, 1.7, 99, 500 + n % 7)

@pixel(units=7, out="height id uv kind")
def lay(x, y):
    n = floor(y)
    lo, hi = seam_at(x, n), seam_at(x, n + 1)
    if y < lo:
        n -= 1
        hi, lo = lo, seam_at(x, n)
    elif y > hi:
        n += 1
        lo, hi = hi, seam_at(x, n + 1)
    n = n % 7
    z = (x + 7 * rnd(n, 1, 61)) / 7
    m = floor(z)
    e = min(min(y - lo, hi - y), min(z - m, m + 1 - z) * 7)
    return smoothstep(e, 0.008, 0.05), 1 + n, (z - m, (y - lo) / (hi - lo)), 0
t    = lay()
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = t.id, t.uv
    L, W = 1, 0.143
    a, b, sk = uv[0] * L, uv[1] * W, 1501 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1501) < 0.35:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1501))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1501))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1501) - 0.5) - near + 0.125 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.25 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1501) + 0.65 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1501) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 7 * (0.75 + 0.5 * rnd(me, 7, 1501)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1501) < 0.1:
            ca, cb = L * rnd(me, 13 + k, 1501), W * (0.1 + 0.8 * rnd(me, 16 + k, 1501)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1501))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=5451).value, tile_random(t.id, seed=2569).value
soft = fbm(freq=6, octaves=6, gain=0.58, seed=3808)
line = (0.5 + (w.grain - 0.5) * (0.5 + 0.8 * grain)).clamp()
body = ramp(line, [(0.0, "#7a5230"), (0.33, "#a37344"), (0.67, "#bf925c"), (1.0, "#d2ad79")])
body = body * (1 + 0.45 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
walk = soft.smoothstep(0.42, 0.72) * wear
body = mix(body, body * 0.6 + 0.22, walk * 0.6)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=2.2, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.44 + 0.12 * (1 - line) + 0.28 * walk, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
