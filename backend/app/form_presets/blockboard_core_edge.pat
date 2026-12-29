# Blockboard edges, 30 cm across: stacked sheets seen from the side, small end-grain blocks sandwiched between long veneers
vary = 0.5  # how much one piece differs from the next
grain= 0.6  # contrast of the grain
@pixel(units=12, out="height id uv kind ring")
def lay(x, y):
    j = floor(y / 3)
    v = y - 3 * j
    if v < 0.55:
        k = floor(v / 0.275)
        return smoothstep(min(v % 0.275, 0.275 - v % 0.275), 0.006, 0.04), 1 + k + 2 * j, (x / 12, v / 0.55), 1, 0
    if v > 2.45:
        return smoothstep(min(v - 2.45, 3 - v), 0.006, 0.04), 20 + j, (x / 12, (v - 2.45) / 0.55), 1, 0
    z = x / 2.4 + rnd(j, 1, 98)
    i = floor(z)
    u = z - i
    me = i % 5 + 5 * j
    s = 0.12 * (rnd(me, 2, 98) - 0.5)
    r = hypot((u - 0.5) * 2.4 - 3 * (rnd(me, 3, 98) - 0.5), v + 1.2 - 5 * (rnd(me, 4, 98) > 0.5)) * (3 + 3 * rnd(me, 5, 98))
    f = r - floor(r)
    return smoothstep(min(min(u, 1 - u) * 2.4, min(v - 0.55, 2.45 - v)), 0.006, 0.05), 40 + me, (u, (v - 0.55) / 1.9), 0, smoothstep(f, 0.2, 0.85) * (1 - smoothstep(f, 0.88, 1))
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
    a, b, sk = uv[0] * L, uv[1] * W, 1420 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 1420) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 1420))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 1420))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 1420) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 1420) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 1420) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 1 * (0.75 + 0.5 * rnd(me, 7, 1420)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 1420) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 1420), W * (0.1 + 0.8 * rnd(me, 16 + k, 1420)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 1420))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.55 * fine - 0.24 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.36 * fine - 0.5 * pore * 0.6 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=1334).value, tile_random(t.id, seed=3392).value
line = (0.5 + (w.grain - 0.5) * (0.5 + 0.8 * grain)).clamp()
body = ramp(line, [(0.0, "#a86f38"), (0.33, "#c99455"), (0.67, "#deb277"), (1.0, "#eacb99")])
body = mix(body, ramp(line, [(0.0, "#c39f6f"), (0.33, "#d9ba8c"), (0.67, "#e6cfa8"), (1.0, "#eedfc0")]), t.kind.threshold(0.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
body = mix(body, body * "#a86f3f", t.ring * 0.75)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0015, tile_size=0.3, base=surface(albedo=mix("#2b1d13", body, face), roughness=mix(0.9, 0.76 + 0.1 * (1 - line), face), height=0.75 * t.height + (0.1 * r + 0.14 * w.height) * face))
