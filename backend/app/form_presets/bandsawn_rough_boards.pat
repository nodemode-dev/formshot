# Band-sawn green boards, 1.2 m across: fresh off the mill, slanting saw ripples across every board, furry fibres, sap stains and a grading mark
saw   = 0.6  # depth of the saw marks
fresh = 0.6  # fresh yellow or dull grey
@pixel(units=6, out="height id uv saw_ joint")
def mill(x, y):
    i = floor(x)
    u = x - i
    e = min(u, 1 - u) + 0.01 * fbm(x, y, 0.2, 0.5, 41, 4)
    s = y * (9 + floor(4 * rnd(i, 1, 42))) + (u - 0.5) * (rnd(i, 2, 42) - 0.5) * 9 + 0.3 * noise(x, y, 0.8, 1.6, 43)
    a = (0.5 + 0.5 * sin(s * 6.28319)) * (0.6 + 0.6 * noise(x, y, 1, 0.9, 44))
    deep = smoothstep(rnd(i, floor(y * 9 / 6), 45), 0.9, 1) * 0
    return smoothstep(e, 0.008, 0.045) - 0.12 * rnd(i, 3, 42), 1 + i, (y / 6, u), a, smoothstep(e, 0.03, 0.008)
t    = mill()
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
    a, b, sk = uv[0] * L, uv[1] * W, 8117 + 7 * me
    knot, near = 0, 0
    if rnd(me, 1, 8117) < 0.6:
        k = min(0.02, 0.16 * W)
        ka, kb = (a - L * (0.15 + 0.7 * rnd(me, 2, 8117))) * 0.6, b - W * (0.2 + 0.6 * rnd(me, 3, 8117))
        d = hypot(ka, kb) / k * (1 + 0.2 * noise(a, b, 0.02, 0.02, sk + 3))
        knot = smoothstep(d, 1, 0.75)
        near = kb / W * exp(-d * d / 6) * 1.5
    v = uv[1] - 0.5 - 1.3 * (rnd(me, 4, 8117) - 0.5) - near + 0.113 * noise(a, b, 0.35, 0.2, sk)
    if W > 0.9 and W < 1.1:
        v = 0.4 * sin(6.28319 * (uv[1] + 0.13)) + 0.225 * noise(a, b, 0.35, 0.3, sk)
    deep = 0.3 + 0.8 * rnd(me, 5, 8117) + 0.585 * noise(a, b, 0.45, 0.9, sk + 1) + 0.5 * (rnd(me, 6, 8117) - 0.5) * sin(6.28319 * uv[0])
    r = hypot(v, deep) * 6 * (0.75 + 0.5 * rnd(me, 7, 8117)) + 0.1 * noise(a, b, 0.1, 0.02, sk + 2)
    yr = r - floor(r)
    late = smoothstep(yr, 0.2, 0.84) * (1 - smoothstep(yr, 0.86, 1))
    fine = fbm(a, b, 0.3, 0.02, sk + 4, 5, 0.78)
    pore = smoothstep(noise(a, b, 0.03, 0.0045, sk + 5), 0.35, 0.8)
    c = 0
    for k in range(3):
        if rnd(me, 10 + k, 8117) < 0.1:
            ca, cb = L * rnd(me, 13 + k, 8117), W * (0.1 + 0.8 * rnd(me, 16 + k, 8117)) + 0.004 * noise(a, 0, 0.05, 9, sk + 6 + k)
            z = abs(a - ca - L * round((a - ca) / L)) / (0.05 + 0.2 * rnd(me, 19 + k, 8117))
            z = 0.0024 * max(1 - z * z, 0)
            c = max(c, smoothstep(abs(b - cb), z + 0.0012, z * 0.5) * smoothstep(z, 0.0002, 0.0012))
    g = 0.72 - 0.5 * late + 0.625 * fine - 0.28 * pore
    return clamp(g, 0, 1), clamp(0.45 + 0.3 * late + 0.42 * fine - 0.5 * pore * 0.7 - c, 0, 1), c, knot
w    = timber()
r    = tile_random(t.id, seed=7110).value
fur  = scratches(count=3500, length=(0.006, 0.025), width=0.0012, angle=70, angle_spread=60, seed=3548)
d    = fine_detail(size=0.02, specks=0.4, pits=0.2, seed=6106)
soft = fbm(freq=4, octaves=7, gain=0.63, seed=3431)
new  = ramp(w.grain, [(0, "#b27a40"), (0.5, "#dba866"), (1, "#eccb93")])
old  = ramp(w.grain, [(0, "#77695a"), (0.5, "#a19380"), (1, "#c4b8a5")])
wood = mix(old, new, (fresh * 1.3 - 0.3 * soft + 0.3 * (r - 0.5)).clamp()) * (0.7 + 0.5 * d.tone)
wood = wood * (1 - 0.3 * saw * (1 - t.saw_)) + 0.05 * fur
wood = mix(wood, "#6a3d1f", w.knots * 0.7)
material(relief=0.012, tile_size=1.2, base=surface(albedo=mix(wood, "#2a1d13", t.joint * 0.85), roughness=0.88, height=0.7 * t.height + 0.2 * saw * t.saw_ + 0.06 * w.height + 0.05 * fur))
