# Louvred shutters, 1.2 m across: slanted slats in painted frames, Mediterranean blue rubbed and flaked at the edges
chips= 0.3  # flaked and worn paint
grime= 0.3  # dirt
@pixel(units=4, out="height id uv joint")
def lay(x, y):
    i = floor(x / 2)
    u = x - 2 * i - 1
    if abs(u) > 0.97:
        return 0.02, 1, (y / 4, 0.5), 1
    if abs(u) > 0.72:
        return 0.95 - 0.1 * smoothstep(abs(u), 0.93, 0.97), 2 + i + 2 * (u > 0), (y / 4, (abs(u) - 0.72) * 4), smoothstep(abs(u), 0.73, 0.72) * 0.5
    if y < 0.26 or y > 3.7 or abs(y - 2) < 0.14:
        return 0.93, 10 + i + 2 * floor(y + 0.5), (u * 0.6 + 0.5, (y * 2) % 1), smoothstep(abs(u), 0.71, 0.72) * 0.6
    z = y * 6
    k = floor(z)
    f = z - k
    return 0.12 + 0.72 * f - 0.6 * smoothstep(f, 0.93, 1), 30 + i + 2 * k, (u * 0.6 + 0.5, f), smoothstep(f, 0.12, 0.0) * 0.6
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
    a, b, sk = uv[0] * L, uv[1] * W, 2456 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 2456) < 0.04:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 2456))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 2456))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 2456) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 2456) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 2456) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 3 * (0.75 + 0.5 * rnd(me, 7, 2456)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 2456) < 0.04:
            ca, cb = L * rnd(me, 13 + k, 2456), W * (0.1 + 0.8 * rnd(me, 16 + k, 2456)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 2456))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.625 * fine - 0.28 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.42 * fine - 0.5 * pore * 0.7 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=1546).value, tile_random(t.id, seed=3636).value
soft = fbm(freq=3, octaves=8, gain=0.66, seed=2853)
line = w.grain
body = ramp(line, [(0.0, "#5c5751"), (0.33, "#7c766e"), (0.67, "#99938a"), (1.0, "#b4aea4")])
body = body * (1 + 0.4 * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=5907)
body = body * (0.8 + 0.4 * d.tone)
p    = peel_off(height=t.height, id=t.id, density=soft, amount=0.55 * chips, size=0.03, rough=0.7, edges=0.7, stretch=3, direction="x", seed=4993)
coat = mix("#2f5f8f", "#4478a6", 0.6 * d.tint + 0.4 * r)
body = mix(coat * (0.86 + 0.28 * d.tone), body, p.gone)
murk = weather(t.height, id=t.id, amount=0.2 + 0.6 * grime, seed=5102)
body = mix(body, "#4a4236", (0.75 * murk.grime + 0.3 * murk.runs).clamp() * (0.3 + grime))
material(relief=0.03, tile_size=1.2, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=mix(0.42 + 0.2 * d.tone, 0.8, p.gone) + 0.12 * murk.grime, height=t.height + 0.03 * w.height + 0.02 * (1 - p.gone) + 0.02 * p.height))
