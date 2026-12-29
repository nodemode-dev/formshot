# Reclaimed block wall, 1.2 m across: offcuts of old beams glued up at different depths, chunky mosaic of grey, red and honey ends
vary = 0.5  # how much one piece differs from the next
age  = 0.4  # dark wax and dirt in the hollows
@pixel(units=12, out="height id uv joint kind")
def lay(x, y):
    j = floor(y)
    v = y - j
    z = x / 3 + rnd(j, 1, 55)
    i = floor(z)
    f = z - i
    c = 0.25 + 0.5 * rnd(i % 4, j, 56)
    k = f > c
    a = f / c
    L = c * 3
    if k:
        a = (f - c) / (1 - c)
        L = (1 - c) * 3
    me = 1 + k + 2 * (i % 4 + 4 * j)
    e = min(min(a, 1 - a) * L, min(v, 1 - v)) + 0.012 * fbm(x, y, 0.3, 0.3, 57, 4)
    return smoothstep(e, 0.006, 0.05) * (0.3 + 0.7 * rnd(me, 1, 58)), me, (a, v), smoothstep(e, 0.03, 0.01), floor(rnd(me, 2, 58) * 3)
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
    a, b, sk = uv[0] * L, uv[1] * W, 8877 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 8877) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 8877))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 8877))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 8877) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 8877) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 8877) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 3 * (0.75 + 0.5 * rnd(me, 7, 8877)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 8877) < 0.3:
            ca, cb = L * rnd(me, 13 + k, 8877), W * (0.1 + 0.8 * rnd(me, 16 + k, 8877)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 8877))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.7 * fine - 0.32 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.48 * fine - 0.5 * pore * 0.8 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=1051).value, tile_random(t.id, seed=4153).value
soft = fbm(freq=6, octaves=8, gain=0.58, seed=7760)
line = w.grain
body = ramp(line, [(0.0, "#6f675c"), (0.33, "#8f8678"), (0.67, "#aaa192"), (1.0, "#c0b8a9")])
body = mix(body, ramp(line, [(0.0, "#6d4d30"), (0.33, "#8f6b46"), (0.67, "#ab8860"), (1.0, "#c4a47d")]), t.kind.threshold(0.5))
body = mix(body, ramp(line, [(0.0, "#4a2416"), (0.33, "#6b3a22"), (0.67, "#885031"), (1.0, "#a16a45")]), t.kind.threshold(1.5))
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
cav  = cavity(t.height, radius=0.012, strength=6).clamp()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=3789)
body = body * (0.8 + 0.4 * d.tone)
body = mix(body, "#2a1c12", ((1 - cav) * 1.6 * age * (0.5 + soft)).clamp())
material(relief=0.035, tile_size=1.2, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.76 + 0.1 * (1 - line), height=t.height + 0.04 * w.height))
