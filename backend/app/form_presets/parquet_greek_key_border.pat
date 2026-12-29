# Greek key border parquet, 1.4 m across: a hooked meander inlaid in dark wood between straight bands, plain boards outside
wear = 0.35  # where feet have worn it pale
vary = 0.5  # how much one piece differs from the next
key = [1, 1, 1, 1, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1]
@helper
def dark(i, j):
    j = j % 12
    if j < 6:
        return key[j * 6 + i % 6]
    return (j == 7) + (j == 11)

@pixel(units=12, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.5) % 12, (y + 0.5) % 12
    i, j = floor(x), floor(y)
    u, v = x - i, y - j
    k = dark(i, j)
    if j > 7.5 and j < 10.5:
        n = floor(x / 6 + 0.37 * j)
        a = x / 6 + 0.37 * j - n
        return smoothstep(min(min(a, 1 - a) * 6, min(v, 1 - v)), 0.01, 0.06), 50 + n % 2 + 2 * j, (a, v), 2
    e = 1
    if dark(i - 1, j) != k:
        e = min(e, u)
    if dark(i + 1, j) != k:
        e = min(e, 1 - u)
    if dark(i, j - 1) != k:
        e = min(e, v)
    if dark(i, j + 1) != k:
        e = min(e, 1 - v)
    return smoothstep(e, 0.01, 0.06), 1 + k + 2 * floor(x / 6), (x / 6 % 1, y / 6 % 1), k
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
    a, b, sk = uv[0] * L, uv[1] * W, 6994 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6994) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6994))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6994))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6994) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6994) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6994) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 9 * (0.75 + 0.5 * rnd(me, 7, 6994)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6994) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 6994), W * (0.1 + 0.8 * rnd(me, 16 + k, 6994)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6994))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=5344).value, tile_random(t.id, seed=510).value
soft = fbm(freq=5, octaves=8, gain=0.58, seed=51)
line = w.grain
body = ramp(line, [(0.0, "#a4835a"), (0.33, "#c2a377"), (0.67, "#d5bb91"), (1.0, "#e3cfab")])
body = mix(body, ramp(line, [(0.0, "#2a201b"), (0.33, "#3a2d25"), (0.67, "#4b3b30"), (1.0, "#5e4b3d")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#7a5230"), (0.33, "#a37344"), (0.67, "#bf925c"), (1.0, "#d2ad79")]), t.kind.threshold(1.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
walk = soft.smoothstep(0.42, 0.72) * wear
body = mix(body, body * 0.6 + 0.22, walk * 0.6)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.4, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.28 * walk, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
