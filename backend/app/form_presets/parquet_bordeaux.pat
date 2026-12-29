# Bordeaux style parquet, 2 m across: framed squares quartered by a cross of rails, each quarter boarded the other way
sun  = 0.35  # bleached by the sun
vary = 0.5  # how much one piece differs from the next
seams= 0.4  # old dirt and wax in the joints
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
    me = 100 * (i + 2 * j)
    if big > 0.43:
        e, k, a, b = framed(fx, fy, 0.43)
        return smoothstep(e, 0.001, 0.005), 1 + k + me, (a, b), 0
    c = 0.035
    if abs(fx) < c:
        return smoothstep(min(c - abs(fx), 0.43 - abs(fy)), 0.001, 0.005), 9 + me, (fy + 0.5, fx / c / 2 + 0.5), 0
    s = 0.43 - c
    a, b = (abs(fx) - c) / s, (abs(fy) - c) / s
    if b < 0:
        return smoothstep(min(c - abs(fy), a * s), 0.001, 0.005), 10 + me + (fx > 0), (a, fy / c / 2 + 0.5), 0
    e = min(min(a, 1 - a), min(b, 1 - b)) * s
    if (fx > 0) != (fy > 0):
        a, b = b, a
    n = floor(b * 5)
    f = b * 5 - n
    return smoothstep(min(e, min(f, 1 - f) * s / 5), 0.001, 0.005), 20 + n + 8 * (fx > 0) + 16 * (fy > 0) + me, (a, f), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 5447 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5447) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5447))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5447))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5447) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5447) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5447) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 5447)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5447) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 5447), W * (0.1 + 0.8 * rnd(me, 16 + k, 5447)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5447))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.588 * fine - 0.26 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.39 * fine - 0.5 * pore * 0.65 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=2209).value, tile_random(t.id, seed=6587).value
soft = fbm(freq=4, octaves=8, gain=0.66, seed=8814)
line = w.grain
body = ramp(line, [(0.0, "#6d4d30"), (0.33, "#8f6b46"), (0.67, "#ab8860"), (1.0, "#c4a47d")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
pale = fbm(freq=2, octaves=5, gain=0.55, seed=2339).smoothstep(0.35, 0.65) * sun
body = mix(body, mix("#b9a98f", "#d6cab4", line), pale * 0.7)
dirt = (1 - t.height.blur(0.004)).smoothstep(0.02, 0.6) * soft.smoothstep(0.25, 0.6) * seams
body = mix(body, "#33241a", dirt)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=2, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.6 + 0.12 * (1 - line) + 0.15 * pale + 0.2 * dirt, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
