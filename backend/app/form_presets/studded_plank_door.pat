# Studded castle door, 1.4 m across: broad oak planks behind wrought iron straps, rows of square-headed studs, rust weeping down
rust  = 0.45  # rust on the iron
age   = 0.5  # age of the oak
@pixel(units=4, out="height id uv iron joint")
def door(x, y):
    i = floor(x)
    u = x - i
    z = y - 2 * floor(y / 2) - 1
    strap = 0.13 + 0.05 * smoothstep(abs(x % 2 - 1), 0.8, 1) - abs(z)
    e = min(u, 1 - u) + 0.01 * fbm(x, y, 0.3, 1.2, 65, 4)
    px, py = (x + 0.5) % 1 - 0.5, 0
    a, b = x - floor(x) - 0.5, z
    if abs(z) > 0.3:
        b = abs(z) - 0.65
    s = max(abs(a) , abs(b))
    stud = 0.075 - s
    if stud > 0:
        return 0.8 + 0.2 * min(stud / 0.05, 1), 50, (0.5, 0.5), 1, 0
    if strap > 0:
        return 0.72 + 0.03 * smoothstep(strap, 0, 0.02) + 0.02 * noise(x, y, 0.12, 0.12, 66), 51, (x / 4, z), 1, smoothstep(stud, -0.02, 0) * 0.6
    return 0.6 * smoothstep(e, 0.005, 0.045) - 0.05 * rnd(i, 1, 67), 1 + i, (y / 4, u), 0, max(smoothstep(e, 0.03, 0.01), 0.7 * max(smoothstep(strap, -0.04, 0), smoothstep(stud, -0.04, 0)))
t    = door()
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
    a, b, sk = uv[0] * L, uv[1] * W, 4150 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 4150) < 0.25:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 4150))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 4150))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 4150) - 0.5) - near + 0.113 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.225 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 4150) + 0.585 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 4150) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 4150)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 4150) < 0.6:
            ca, cb = L * rnd(me, 13 + k, 4150), W * (0.1 + 0.8 * rnd(me, 16 + k, 4150)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 4150))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.775 * fine - 0.36 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.54 * fine - 0.5 * pore * 0.9 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(t.id, seed=6959).value
d    = fine_detail(size=0.025, specks=0.4, pits=0.4, seed=1881)
runs = weather(t.height, id=t.id, amount=0.4, run_length=0.2, seed=3523)
oak  = ramp(w.grain, [(0, "#3a2a1e"), (0.5, "#5f4632"), (1, "#8a6a4c")])
old  = ramp(w.grain, [(0, "#4a423a"), (0.5, "#6f655a"), (1, "#968b7d")])
wood = mix(oak, old, (age * (0.5 + 0.8 * (r - 0.3))).clamp()) * (0.7 + 0.5 * d.tone)
wood = mix(mix(wood, "#6b3a20", (runs.runs * rust).clamp()), "#1f1712", (t.joint + 0.8 * w.checks).clamp())
red  = (fbm(freq=9, octaves=7, gain=0.68, seed=8030) - 0.72 + 0.5 * rust).smoothstep(0, 0.12)
steel = mix("#8d8a88", "#b1aeab", d.tone)
rusty = mix("#4a2a1b", "#93542b", d.tint)
bare = t.iron * (1 - red).threshold(0.5)
material(relief=0.022, tile_size=1.4, base=surface(albedo=mix(mix(wood, rusty, t.iron), steel, bare), roughness=mix(mix(0.84, 0.88, t.iron), 0.48, bare), height=t.height + 0.06 * w.height * (1 - t.iron) + 0.04 * d.height * t.iron, metallic=bare))
