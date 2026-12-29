# White picket fence, 1.6 m across: pointed white pales on two rails with a shadowy hedge behind, paint thin on the tips
chips = 0.3  # flaked paint
green = 0.35  # algae near the ground
@pixel(units=8, out="e id uv lift nail foot")
def pale(x, y):
    i = floor(x)
    u = x - i - 0.5
    top = 0.9 + 0.06 * (rnd(i, 1, 61) - 0.5)
    w = 0.33
    e = min(w - abs(u), 7.75 - y)
    e = min(e, (y - top - abs(u) * 1.1) * 0.67)
    n = min(hypot(abs(u) - 0.12, y - 2.4), hypot(abs(u) - 0.12, y - 6))
    if e > 0:
        return e, 1 + i, (y / 8, u / w / 2 + 0.5), 1 - 0.12 * smoothstep(e, 0.05, 0), smoothstep(n, 0.045, 0.03), y / 8
    r = 0.32 - min(abs(y - 2.4), abs(y - 6))
    if r > 0:
        return r, 20 + (y > 4), (x / 8, r), 0.5, 0, y / 8
    return max(e, r), 0, (0, 0), 0, 0, 0
f    = pale()
top  = f.e.smoothstep(0, 0.02)
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = f.id, f.uv
    dx, dy = texel, texel
    if f.id(x + dx, y) != me:
        dx = -dx
    if f.id(x, y + dy) != me:
        dy = -dy
    p, q = f.uv(x + dx, y), f.uv(x, y + dy)
    p, q = p - uv, q - uv
    p, q = p - round(p), q - round(q)
    L = 2 ** (round(-2.8854 * log(max(hypot(p[0] / dx, q[0] / dy), 0.02))) / 2)
    W = 2 ** (round(-2.8854 * log(max(hypot(p[1] / dx, q[1] / dy), 0.02))) / 2)
    a, b, sk = uv[0] * L, uv[1] * W, 4134 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4134) < 0.15:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4134))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4134))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4134) - 0.5) - near + 0.113 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.225 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4134) + 0.585 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4134) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 3 * (0.75 + 0.5 * rnd(me, 7, 4134)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4134) < 0.3:
            ca, cb = L * rnd(me, 13 + k, 4134), W * (0.1 + 0.8 * rnd(me, 16 + k, 4134)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4134))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.7 * fine - 0.32 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.48 * fine - 0.5 * pore * 0.8 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(f.id, seed=67).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=7845)
p    = peel_off(height=f.lift, id=f.id, amount=0.6 * chips, size=0.03, edges=0.8, stretch=4, direction="y", seed=2087)
bush = fbm(freq=22, octaves=6, gain=0.8, seed=7778)
hedge = ramp(bush, [(0.3, "#1f2917"), (0.55, "#34441f"), (0.75, "#566b32")])
wood = mix(ramp(w.grain, [(0, "#5f5850"), (1, "#a89e91")]), mix("#d9d6cc", "#e9e7df", d.tint) * (0.86 + 0.12 * r + 0.14 * d.tone), 1 - p.gone)
slime = (f.foot - 0.72 + 0.35 * fbm(freq=8, octaves=6, seed=5772)).smoothstep(0, 0.3) * green
wood = mix(mix(wood, "#6b7348", slime), "#6b4a35", f.nail * 0.8)
material(relief=0.04, tile_size=1.6, base=surface(albedo=mix(hedge, wood, top), roughness=0.55 + 0.25 * p.gone * top + 0.35 * (1 - top), height=mix(0.18 * bush, 0.3 + 0.55 * f.lift + 0.04 * w.height + 0.02 * r - 0.03 * p.gone - 0.03 * f.nail, top)))
