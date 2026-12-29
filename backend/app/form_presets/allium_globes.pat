# Allium globes, 50 cm across: big purple globes of hundreds of little stars on thin stalks, with air and green between
open_stars = 0.6   # how loose the globes are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein stalk far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_stalk = 0
    q_far = 0
    st = 0
    for lay in range(2):
        s = 3671 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 0.7:
                    dx, dy = px - i - 0.5 - 0.55 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.55 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.72 + 0.3 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        f1 = log(max(tan(asin(min(q, 0.999)) / 2), 0.0005))
                        p1, p2 = (13 * th + 8 * f1) / 6.2832, (8 * th - 13 * f1) / 6.2832
                        c1, c2 = floor(p1), floor(p2)
                        a1, a2 = p1 - c1 - 0.5, p2 - c2 - 0.5
                        o, s1 = (8 * a1 - 13 * a2) / 15.2643, (13 * a1 + 8 * a2) / 15.2643
                        nn = c1 * 8 - c2 * 13 + 2000
                        r1 = hypot(s1, o)
                        t1 = atan2(s1, o) + 6.2832 * rnd(nn, a + 3 * b, 3680)
                        t1 = t1 - 1.0472 * round(t1 / 1.0472)
                        star = 0.2 * sin(3.1416 * clamp(0.08 + r1 * cos(t1) * (1.62 + 0.25 * open_stars), 0, 1)) ** 0.7 - abs(r1 * sin(t1))
                        dome0 = sqrt(max(1 - q * q, 0))
                        e = star if q < 0.97 else 0
                        w = smoothstep(r1, 0.14, 0.08)
                        zz = 0.8 * dome0 + 0.12 * r1 + 0.06 * w
                        if e <= 0 and q < 0.86:
                            e, w, zz = 0.01, 0, 0.62 * dome0 - 0.1
                            st = 1
                        else:
                            st = 0
                        if e > 0:
                            z = 0.1 + 0.1 * lay + 0.7 * 0.1 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_stalk = st
                                q_far = q
    return best, me, ve, q_stalk, q_far
gr   = plants(habit="grass", count=500, size=0.16, leaf=0.012, fullness=0.6, upright=0.3, dead=0.1, seed=3690)
gc   = mix("#33552a", "#6f9447", tile_random(gr.id, seed=3691).value) * (0.6 + 0.5 * gr.tip)
f    = foliage()
r, s = tile_random(f.id, seed=3696).value, tile_random(f.id, seed=3697).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3698)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3699)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp((0.6 * r + 0.4 * s), [(0, "#7a4a9c"), (0.5, "#9a62b4"), (1, "#c08fcf")]), "#5f6a3f", f.stalk * 0.8)
col  = mix(col, "#dfe0a0", f.vein * 0.7) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix(mix("#1f2415", "#3a3620", g), gc, gr.leaf), col, on), roughness=mix(0.92, 0.6, on), height=mix(gr.leaf * (0.05 + 0.22 * gr.height), f.h + 0.02 * d.height, on))
material(relief=0.11 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
