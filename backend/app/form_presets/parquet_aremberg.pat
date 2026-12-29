# Aremberg style parquet, 1.8 m across: framed panels crossed by one woven diagonal pair, each field of three boards with a dark square
wear = 0.35  # where feet have worn it pale
vary = 0.5  # how much one piece differs from the next
@helper
def lattice(p, q, P, w):
    k, l = floor(p / P), floor(q / P)
    a, b = p - (k + 0.5) * P, q - (l + 0.5) * P
    up = (k + l) % 2
    if abs(a) < w / 2 and (abs(b) >= w / 2 or up < 0.5):
        if up > 0.5:
            l += sign(b)
            b -= sign(b) * P
        return min(w / 2 - abs(a), P - w / 2 - abs(b)), 1 + 4 * (k + 8) + 80 * (l + 8), b / (2 * P - w) + 0.5, a / w + 0.5, 0
    if abs(b) < w / 2:
        if up < 0.5:
            k += sign(a)
            a -= sign(a) * P
        return min(w / 2 - abs(b), P - w / 2 - abs(a)), 2 + 4 * (k + 8) + 80 * (l + 8), a / (2 * P - w) + 0.5, b / w + 0.5, 0
    k, l = round(p / P), round(q / P)
    s = P - w
    a, b = (p - k * P) / s, (q - l * P) / s
    return (0.5 - max(abs(a), abs(b))) * s, 3 + 4 * (k + 8) + 80 * (l + 8), a + 0.5, b + 0.5, 1
@helper
def framed(u, v, H):
    """four boards round a panel, each butting against the next"""
    n = 0
    for k in range(4):
        if v < -H and u < H:
            return min(min(v + 0.5, -H - v), min(u + 0.5, H - u)), k, (u + 0.5) / (0.5 + H), (v + 0.5) / (0.5 - H)
        u, v = v, -u
    return -1, 0, 0.5, 0.5

@pixel(units=2, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.035) % 2, (y + 0.035) % 2
    i, j = floor(x), floor(y)
    fx, fy = x - i - 0.5, y - j - 0.5
    big = max(abs(fx), abs(fy))
    if big > 0.43:
        e, k, a, b = framed(fx, fy, 0.43)
        return smoothstep(e, 0.001, 0.005), 1 + k + 8 * (i + 2 * j), (a, b), 1
    p, q = (fx + fy) * 0.70711, (fx - fy) * 0.70711
    P, w = 0.304, 0.075
    e, me, a, b, f = lattice(p + P / 2, q + P / 2, P, w)
    kind = 1 - f
    if f > 0.5:
        s = P - w
        c = 0.17 - max(abs(a - 0.5), abs(b - 0.5))
        if c > 0:
            return smoothstep(min(c * s, 0.43 - big), 0.001, 0.005), 90 + me + 3000 * (i + 2 * j), (a, b), 2
        if me % 8 > 3.5:
            a, b = b, a
        n = floor(b * 3)
        e = min(min(e, -c * s), min(b * 3 - n, n + 1 - b * 3) * s / 3)
        me += 900 * (1 + n)
        b = b * 3 - n
    return smoothstep(min(e, 0.43 - big), 0.001, 0.005), 100 + me + 4000 * (i + 2 * j), (a, b), kind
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
    a, b, sk = uv[0] * L, uv[1] * W, 5807 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5807) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5807))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5807))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5807) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5807) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5807) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 5807)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5807) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 5807), W * (0.1 + 0.8 * rnd(me, 16 + k, 5807)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5807))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=2553).value, tile_random(t.id, seed=1171).value
soft = fbm(freq=4, octaves=7, gain=0.62, seed=94)
line = w.grain
body = ramp(line, [(0.0, "#a4835a"), (0.33, "#c2a377"), (0.67, "#d5bb91"), (1.0, "#e3cfab")])
body = mix(body, ramp(line, [(0.0, "#713822"), (0.33, "#934f31"), (0.67, "#ae6a43"), (1.0, "#c28559")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#2a201b"), (0.33, "#3a2d25"), (0.67, "#4b3b30"), (1.0, "#5e4b3d")]), t.kind.threshold(1.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
walk = soft.smoothstep(0.42, 0.72) * wear
body = mix(body, body * 0.6 + 0.22, walk * 0.6)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.8, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.36 + 0.14 * (1 - line) + 0.28 * walk, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
