# Yosegi patchwork, 30 cm across: triangles of geometric wood mosaic, every one another pattern, checks, zigzags, cubes and stripes
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=4, out="height id uv kind")
def lay(x, y):
    j = floor(y)
    u = x - y / 2
    i = floor(u)
    fz, fu = y - j, u - i
    k = (fu + fz > 1) * 1
    c = floor(i + j / 2 + 0.25) % 4 + 4 * j
    m = floor(rnd(c, k, 47) * 6)
    e = min(min(fz, 1 - fz), min(min(fu, 1 - fu), abs(fu + fz - 1))) * 0.9
    X, Y = x * 8, y * 8
    p, a, b, ka = 0, X, Y, 1
    if m < 1:
        p, a, b, ka = floor(Y * 1.5) % 3, X / 8, Y * 1.5, 9
    elif m < 2:
        p, a, b = (floor(X) + floor(Y)) % 2 * 2, X, Y
    elif m < 3:
        b = Y + 2 * abs((X / 4) % 1 - 0.5) * 2
        p = floor(b) % 4
    elif m < 4:
        a, b = (X + Y) / 2, (X - Y) / 2
        p = floor(a) % 2 + 2 * (floor(b) % 2)
    elif m < 5:
        a, b = X - Y / 2, Y
        p = ((a % 1 + b % 1 > 1) + floor(b)) % 2 * 3
    else:
        a, b = X + 2 * (floor(Y) % 2), Y
        a = a / 4
        ka = 4
        p = 1 + floor(rnd(floor(a) % 8, floor(b) % 32, 48) * 3)
    f = min(min(a % 1, 1 - a % 1) * ka, min(b % 1, 1 - b % 1))
    return smoothstep(min(e, f * 0.12), 0.0, 0.01), 1 + floor(a) % 64 + 64 * (floor(b) % 64), (a % 1, b % 1), p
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
    a, b, sk = uv[0] * L, uv[1] * W, 1219 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1219) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1219))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1219))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1219) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1219) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1219) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 1219)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1219) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 1219), W * (0.1 + 0.8 * rnd(me, 16 + k, 1219)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1219))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=7325).value, tile_random(t.id, seed=4399).value
line = w.grain
body = ramp(line, [(0.0, "#cbbfa3"), (0.33, "#dcd2ba"), (0.67, "#e7dfcb"), (1.0, "#eee8d9")])
body = mix(body, ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#6e1f10"), (0.33, "#97341b"), (0.67, "#b54c2a"), (1.0, "#c8653f")]), t.kind.threshold(1.5))
body = mix(body, ramp(line, [(0.0, "#6d4d30"), (0.33, "#8f6b46"), (0.67, "#ab8860"), (1.0, "#c4a47d")]), t.kind.threshold(2.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0005, tile_size=0.3, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
