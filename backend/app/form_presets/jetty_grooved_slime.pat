# Grooved jetty boards, 1.2 m across: anti-slip decking over dark water, green slime lying in the grooves, wet patches and gull streaks
slime = 0.5  # algae
wet   = 0.45  # how wet it is
@pixel(units=6, out="height id uv groove joint bolt")
def deck(x, y):
    i = floor(y)
    v = y - i
    e = min(v, 1 - v) + 0.008 * fbm(x, y, 0.4, 0.2, 25, 4)
    g = v * 10
    f = abs(g - floor(g) - 0.5) * 2
    c = min(hypot(x - 0.6, v - 0.5), hypot(x - 5.4, v - 0.5))
    n = smoothstep(c, 0.13, 0.115)
    s = smoothstep(e, 0.055, 0.075)
    return s * (0.72 + 0.12 * smoothstep(f, 0.75, 0.35) * (1 - n) + 0.05 * n + 0.05 * rnd(i, 1, 26)), 1 + i, (x / 6, v), smoothstep(f, 0.4, 0.8) * s, 1 - s, n * smoothstep(c, 0.03, 0.045)
t    = deck()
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
    a, b, sk = uv[0] * L, uv[1] * W, 6203 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 6203) < 0.3:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 6203))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 6203))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 6203) - 0.5) - near + 0.087 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.175 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 6203) + 0.455 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 6203) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 5 * (0.75 + 0.5 * rnd(me, 7, 6203)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 6203) < 0.4:
            ca, cb = L * rnd(me, 13 + k, 6203), W * (0.1 + 0.8 * rnd(me, 16 + k, 6203)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 6203))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.775 * fine - 0.36 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.54 * fine - 0.5 * pore * 0.9 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(t.id, seed=5642).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.25, seed=5640)
damp = fbm(freq=3, octaves=7, gain=0.6, seed=8254)
grow = (0.55 * t.groove + 0.9 * damp + 0.3 * d.tint - 1.25 + 0.9 * slime).smoothstep(0, 0.3) * (1 - t.joint)
pool = (damp + 0.18 * t.groove - 0.75 + 0.55 * wet).smoothstep(0, 0.12) * (1 - t.joint)
wood = ramp(w.grain, [(0, "#574e45"), (0.5, "#857a6d"), (1, "#aca193")]) * (0.8 + 0.3 * r) * (0.7 + 0.55 * d.tone)
wood = mix(wood, mix("#3b4720", "#7a8a3a", d.tone), grow * 0.88)
wood = mix(mix(wood, "#2a2019", 0.7 * w.checks), "#6d5a4c", t.bolt)
material(relief=0.02, tile_size=1.2, base=surface(albedo=mix(wood * (1 - 0.42 * pool), "#1f2422", t.joint), roughness=(0.88 - 0.68 * pool - 0.1 * grow) * (1 - 0.6 * t.joint), height=t.height + 0.05 * w.height * (1 - t.joint) + 0.03 * grow * d.height - 0.06 * t.bolt))
