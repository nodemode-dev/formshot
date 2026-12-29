# Hexagon parquet of six wedges, 1.3 m across: honeycomb blocks each glued from six triangles, light and dark by turns like a pinwheel
vary = 0.5  # how much one piece differs from the next
seams= 0.4  # old dirt and wax in the joints
@helper
def hexcell(x, y, N, R):
    """nearest centre of a honeycomb, N across and R rows: way from it, column, row"""
    z = y * R / units
    X = x * N / units
    best, dx, dy, ci, cj = 9, 0, 0, 0, 0
    for m in range(2):
        j = 2 * round((z - m) / 2) + m
        i = round(X - 0.5 * m)
        px, py = X - i - 0.5 * m, (z - j) * 0.866
        if hypot(px, py) < best:
            best, dx, dy, ci, cj = hypot(px, py), px, py, i % N, j % R
    return dx, dy, ci, cj

@pixel(units=6, out="height id uv kind")
def lay(x, y):
    x, y = (x + 0.2) % 6, (y + 0.3) % 6
    dx, dy, i, j = hexcell(x, y, 5, 6)
    a = atan2(dy, dx) / 1.0472 + 6.5
    s = floor(a)
    f = (a - s - 0.5) * 1.0472
    r = hypot(dx, dy)
    p, q = r * cos(f), r * sin(f)
    return smoothstep(min((0.5 - p) * 1.2, r * sin(0.5236 - abs(f)) * 1.2), 0.004, 0.02), 1 + s % 6 + 6 * (i + 5 * j), (q / 0.57735 + 0.5, p * 2), s % 2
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
    a, b, sk = uv[0] * L, uv[1] * W, 4118 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4118) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4118))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4118))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4118) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4118) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4118) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 4118)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4118) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 4118), W * (0.1 + 0.8 * rnd(me, 16 + k, 4118)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4118))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.475 * fine - 0.2 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.3 * fine - 0.5 * pore * 0.5 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=5364).value, tile_random(t.id, seed=3722).value
soft = fbm(freq=5, octaves=7, gain=0.62, seed=3895)
line = w.grain
body = ramp(line, [(0.0, "#6e1f10"), (0.33, "#97341b"), (0.67, "#b54c2a"), (1.0, "#c8653f")])
body = mix(body, ramp(line, [(0.0, "#a4835a"), (0.33, "#c2a377"), (0.67, "#d5bb91"), (1.0, "#e3cfab")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
dirt = (1 - t.height.blur(0.004)).smoothstep(0.02, 0.6) * soft.smoothstep(0.25, 0.6) * seams
body = mix(body, "#33241a", dirt)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0016, tile_size=1.3, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.3 + 0.1 * (1 - line) + 0.2 * dirt, face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
