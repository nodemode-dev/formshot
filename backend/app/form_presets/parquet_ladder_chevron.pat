# Ladder and point parquet, 1.8 m across: columns of slanted boards parted by ladder strips of short dark rungs
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=6, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.37) % 6, (y + 0.29) % 6
    c = floor(x / 3)
    u = x - 3 * c
    if u < 0.9:
        v = y * 1.5
        n = floor(v)
        a = u / 0.9
        if a < 0.2 or a > 0.8:
            g = (a > 0.8) * 1
            z = (y + 1.3 * g) / 3
            m = floor(z)
            return smoothstep(min(min(a % 0.8, 0.2 - a % 0.8) * 0.9, min(z - m, m + 1 - z) * 3), 0.005, 0.02), 1 + c + 2 * g + 4 * (m % 2), (z - m, (a % 0.8) * 5), 0
        return smoothstep(min(min(v - n, n + 1 - v) * 0.66, min(a - 0.2, 0.8 - a) * 0.9), 0.005, 0.02), 20 + c + 2 * (n % 9), (a, v - n), 1
    a = (u - 0.9) / 2.1
    s = a
    if a > 0.5:
        s = 1 - a
    v = (y + s * 1.6) * 2
    n = floor(v)
    f = v - n
    e = min(min(a, abs(a - 0.5)) * 2.1, min(min(f, 1 - f) * 0.39, (1 - a) * 2.1))
    return smoothstep(e, 0.005, 0.02), 60 + c + 2 * (a > 0.5) + 4 * (n % 12), (s * 2, f), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 871 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 871) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 871))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 871))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 871) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 871) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 871) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 871)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 871) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 871), W * (0.1 + 0.8 * rnd(me, 16 + k, 871)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 871))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=8857).value, tile_random(t.id, seed=8803).value
line = w.grain
body = ramp(line, [(0.0, "#672c1a"), (0.33, "#8b4528"), (0.67, "#a65d39"), (1.0, "#bb764f")])
body = mix(body, ramp(line, [(0.0, "#2a201b"), (0.33, "#3a2d25"), (0.67, "#4b3b30"), (1.0, "#5e4b3d")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.8, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
