# Hewn log cabin wall, 2.4 m across: squared logs dressed with a broad axe, wide bands of pale lime chinking between
vary = 0.5  # how much one piece differs from the next
sun  = 0.35  # bleached by the sun
grime= 0.3  # dirt
@pixel(units=5, out="height id uv joint chink")
def lay(x, y):
    j = floor(y)
    v = y - j
    e = min(v, 1 - v) + 0.035 * noise(x, y, 1.2, 0.8, 33) + 0.012 * fbm(x, y, 0.2, 0.2, 34, 4)
    k = smoothstep(e, 0.16, 0.13)
    cut = scoop(x, y, 0.42, 0.7, 35 + j)
    return mix(0.75 + 0.16 * cut * smoothstep(e, 0.12, 0.3) - 0.2 * smoothstep(e, 0.24, 0.13), 0.42 + 0.1 * smoothstep(e, 0.13, 0.0), k), 1 + j, (x / 5, v), smoothstep(abs(e - 0.145), 0.014, 0.004) * 0.7, k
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
    a, b, sk = uv[0] * L, uv[1] * W, 6086 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6086) < 0.25:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6086))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6086))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6086) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6086) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6086) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 6086)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6086) < 0.7:
            ca, cb = L * rnd(me, 13 + k, 6086), W * (0.1 + 0.8 * rnd(me, 16 + k, 6086)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6086))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.775 * fine - 0.36 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.54 * fine - 0.5 * pore * 0.9 - c, 0, 1), c, knot
w    = timber()
r, q = tile_random(t.id, seed=3276).value, tile_random(t.id, seed=6386).value
soft = fbm(freq=5, octaves=6, gain=0.58, seed=7263)
line = w.grain
body = ramp(line, [(0.0, "#6f675c"), (0.33, "#8f8678"), (0.67, "#aaa192"), (1.0, "#c0b8a9")])
body = body * (1 + vary * 0.7 * (r - 0.5)) * mix("#f2e2d0", "#ffffff", q)
body = mix(body, "#2a1c12", (0.7 * w.checks + 0.45 * w.knots).clamp())
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=6631)
body = body * (0.8 + 0.4 * d.tone)
murk = weather(t.height, id=t.id, amount=0.2 + 0.6 * grime, seed=1594)
body = mix(body, "#4a4236", (0.75 * murk.grime + 0.3 * murk.runs).clamp() * (0.3 + grime))
pale = fbm(freq=2, octaves=6, gain=0.6, seed=5394).smoothstep(0.3, 0.65) * sun
body = mix(body, mix("#8f8779", "#c4bbaa", line), pale * 0.8)
lime = mix("#cfc6b2", "#e2dac8", soft) * (0.76 + 0.45 * d.tone)
body = mix(body, lime, t.chink)
material(relief=0.035, tile_size=2.4, base=surface(albedo=mix(body, "#1f1711", t.joint * 0.85), roughness=0.76 + 0.1 * (1 - line) + 0.12 * murk.grime + 0.2 * pale, height=t.height + 0.07 * w.height))
