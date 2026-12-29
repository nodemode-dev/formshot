# Garden roses, 40 cm across: full-blown roses packed cheek to cheek, petals wound in a spiral, blush, peach and cream
blush = 0.5        # from cream to pink
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein g far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_g = 0
    q_far = 0
    for lay in range(2):
        s = 1961 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.5 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.5 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.72 + 0.28 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u) + 6.2832 * rnd(a, b, s + 6)
                        rr = q * (1 + 0.05 * sin(5 * th + 9 * q)) + 0.02 * noise(x, y, 0.3, 0.3, 7)
                        sp = rr * 5.2 * (1.15 - 0.3 * rr) - th / 6.2832 * (1 if rnd(a, b, s + 7) < 0.5 else -1)
                        ring = floor(sp)
                        ph = th * (1.5 + 0.0 * ring) + ring * 2.2
                        g = sp - ring
                        lip = 0.16 * abs(sin(ph))
                        edge = 1 - lip
                        e = 1 - rr - 0.08 * abs(sin(th * 2.5))
                        fold = smoothstep(g, 1.0, 0.75)
                        zz = 0.62 * (1 - rr) ** 0.7 + 0.2 * g ** 1.5 * smoothstep(g, 1.0, 0.9) + 0.06 * sin(ph * 2) * g
                        w = smoothstep(g, 0.25, 0.0)
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_g = g
                                q_far = rr
    return best, me, ve, q_g, q_far
f    = foliage()
r    = tile_random(f.id, seed=1991).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1993)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1994)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp((0.55 * r + 0.75 * blush - 0.15).clamp(), [(0, "#e9dcc2"), (0.35, "#e8bfa4"), (0.7, "#d98f95"), (1, "#b8536e")]), mix("#d8925e", "#c4506a", blush), (1 - f.far) * 0.55) * (0.72 + 0.4 * f.g)
col  = mix(col, "#8f3a4a", f.vein * 0.45) * (0.75 + 0.3 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#263a1c", "#46662f", g), col, on), roughness=mix(0.92, 0.55 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.08 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
