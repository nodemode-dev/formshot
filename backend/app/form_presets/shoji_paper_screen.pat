# Shoji screen, 1.2 m across: tall panes of rice paper behind a slender cedar grid, fibres showing in the light
vary = 0.5  # how much one strip differs from the next
aged = 0.4  # darkened by age
@pixel(units=4, out="e id uv lift")
def lay(x, y):
    i = round(x)
    a = abs(x - i)
    k = round(y * 1.5)
    b = abs(y * 1.5 - k) / 1.5
    wide = 0.02 + 0.045 * (i % 4 == 0)
    wide2 = 0.018 + 0.05 * (k % 6 == 0)
    if wide - a > 0 and (i % 4 == 0 or wide2 - b < 0 or k % 6 != 0):
        return wide - a, 1 + i % 4, (y / 4, (x - i) / wide / 2 + 0.5), 1
    return max(wide2 - b, wide - a), 10 + k % 6, (x / 4 % 1, (y * 1.5 - k) / wide2 / 3 + 0.5), 0
l    = lay()
long = scratches(count=700, length=(0.02, 0.08), width=0.0012, angle_spread=360, curve=0.6, seed=5435)
@pixel(units=1, out="grain height checks knots")
def timber(x, y):
    me, uv = l.id, l.uv
    dx, dy = texel, texel
    if l.id(x + dx, y) != me:
        dx = -dx
    if l.id(x, y + dy) != me:
        dy = -dy
    p, q = l.uv(x + dx, y), l.uv(x, y + dy)
    p, q = p - uv, q - uv
    p, q = p - round(p), q - round(q)
    L = 2 ** (round(-2.8854 * log(max(hypot(p[0] / dx, q[0] / dy), 0.02))) / 2)
    W = 2 ** (round(-2.8854 * log(max(hypot(p[1] / dx, q[1] / dy), 0.02))) / 2)
    a, b, sk = uv[0] * L, uv[1] * W, 3464 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 3464) < 0:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 3464))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 3464))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 3464) - 0.5) - near + 0.05 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.1 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 3464) + 0.26 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 3464) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 4 * (0.75 + 0.5 * rnd(me, 7, 3464)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 3464) < 0:
            ca, cb = L * rnd(me, 13 + k, 3464), W * (0.1 + 0.8 * rnd(me, 16 + k, 3464)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 3464))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.438 * fine - 0.18 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.27 * fine - 0.5 * pore * 0.45 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(l.id, seed=5474).value
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=7004)
top  = l.e.smoothstep(0, 0.014)
wood = ramp(w.grain, [(0.0, "#6b3220"), (0.33, "#8f4c31"), (0.67, "#ac6a48"), (1.0, "#c38663")]) * (1 + vary * 0.6 * (r - 0.5)) * (0.82 + 0.36 * d.tone)
wood = mix(wood, wood * "#8a6a4c", (aged * (0.4 + fbm(freq=3, octaves=6, seed=5533))).clamp())
deep = (1 - top) * top.blur(0.012)
back = (mix("#d8d0bf", "#efe9dc", fbm(freq=5, octaves=6, gain=0.7, seed=5435)) * (0.85 + 0.15 * (1 - long))) * (1 - 0.75 * deep)
material(relief=0.012, tile_size=1.2, base=surface(albedo=mix(back, wood, top), roughness=mix(0.9, 0.55 + 0.1 * (1 - w.grain), top), height=mix(0.12, 0.9 + 0.05 * l.lift + 0.03 * w.height, top)))
