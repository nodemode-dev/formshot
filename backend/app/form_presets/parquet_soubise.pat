# Soubise style parquet, 2.2 m across: framed panels with an inscribed diamond of narrow boards, corners boarded along the slant
vary = 0.5  # how much one piece differs from the next
gloss= 0.4  # polish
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
    x, y = (x + 0.03) % 2, (y + 0.03) % 2
    i, j = floor(x), floor(y)
    fx, fy = x - i - 0.5, y - j - 0.5
    big = max(abs(fx), abs(fy))
    me = 100 * (i + 2 * j)
    if big > 0.44:
        e, k, a, b = framed(fx, fy, 0.44)
        return smoothstep(e, 0.001, 0.005), 1 + k + me, (a, b), 1
    d = abs(fx) + abs(fy)
    side = (fx > 0) + 2 * (fy > 0)
    p, q = (fx + fy) * 0.70711, (fx - fy) * 0.70711
    if d < 0.38:
        a, b = p / 0.5374 + 0.5, q / 0.5374 + 0.5
        if (i + j) % 2 > 0.5:
            a, b = b, a
        n = floor(b * 7)
        f = b * 7 - n
        return smoothstep(min((0.38 - d) * 0.707, min(f, 1 - f) * 0.076), 0.001, 0.005), 10 + n + me, (a, f), 0
    if side == 1 or side == 2:
        p, q = q, p
    if d < 0.44:
        return smoothstep(min(min(d - 0.38, 0.44 - d) * 0.707, min(abs(fx), abs(fy))), 0.001, 0.005), 20 + side + me, (q + 0.5, (d - 0.38) / 0.06), 1
    v = (d - 0.44) / 0.11
    n = floor(v)
    return smoothstep(min(min(v - n, n + 1 - v) * 0.078, 0.44 - big), 0.001, 0.005), 30 + side + 4 * n + me, (q + 0.5, v - n), 0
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
    a, b, sk = uv[0] * L, uv[1] * W, 7840 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 7840) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 7840))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 7840))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 7840) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 7840) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 7840) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 7840)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 7840) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 7840), W * (0.1 + 0.8 * rnd(me, 16 + k, 7840)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 7840))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=7266).value, tile_random(t.id, seed=3188).value
line = w.grain
body = ramp(line, [(0.0, "#5a402c"), (0.33, "#7b5a40"), (0.67, "#977353"), (1.0, "#b18e6b")])
body = mix(body, ramp(line, [(0.0, "#38241a"), (0.33, "#553828"), (0.67, "#6f4e39"), (1.0, "#8a674c")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=2.2, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, (0.2 + 0.07 * (1 - line)) * (1.45 - gloss), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
