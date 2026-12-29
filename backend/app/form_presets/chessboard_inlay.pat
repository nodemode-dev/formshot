# Inlaid chessboard, 50 cm across: eight by eight squares of box and ebony with a rope-banded border let into walnut
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
@pixel(units=20, out="height id uv kind")
def lay(x, y):
    u, v = x - 10, y - 10
    big = max(abs(u), abs(v))
    if big < 8:
        i, j = floor(x / 2), floor(y / 2)
        a, b = x / 2 - i, y / 2 - j
        k = (i + j) % 2
        if k > 0.5:
            a, b = b, a
        return smoothstep(min(min(a, 1 - a), min(b, 1 - b)) * 2, 0, 0.05), 1 + i + 10 * j, (a, b), k
    if big < 8.2 or (big > 8.8 and big < 9):
        return smoothstep(min(abs(big - 8), min(abs(big - 8.2), min(abs(big - 8.8), abs(big - 9)))), 0, 0.03), 120, (x / 20, y / 20), 0
    if big < 8.8:
        s = v
        if abs(v) > abs(u):
            s = u
        p = s * 2.5 + (big - 8.2) * 1.8
        n = floor(p)
        return smoothstep(min(min(p - n, n + 1 - p) * 0.4, min(big - 8.2, 8.8 - big)), 0, 0.03), 130 + n % 50, (p - n, big), n % 2
    a, b = x / 20, y / 20
    if abs(u) > abs(v):
        a, b = b, a
    return smoothstep(min(big - 9, abs(abs(u) - abs(v)) * 0.7), 0, 0.04), 200 + (abs(u) > abs(v)) + 2 * (u + v > 0), (a, b), 2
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
    a, b, sk = uv[0] * L, uv[1] * W, 5419 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 5419) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 5419))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 5419))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 5419) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 5419) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 5419) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 5419)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 5419) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 5419), W * (0.1 + 0.8 * rnd(me, 16 + k, 5419)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 5419))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.4 * fine - 0.16 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.24 * fine - 0.5 * pore * 0.4 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3557).value, tile_random(t.id, seed=5855).value
line = w.grain
body = ramp(line, [(0.0, "#b58f45"), (0.33, "#cba85e"), (0.67, "#dabd7b"), (1.0, "#e6cf98")])
body = mix(body, ramp(line, [(0.0, "#231d1a"), (0.33, "#2e2723"), (0.67, "#3b332d"), (1.0, "#4a4038")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#5a402c"), (0.33, "#7b5a40"), (0.67, "#977353"), (1.0, "#b18e6b")]), t.kind.threshold(1.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0005, tile_size=0.5, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
