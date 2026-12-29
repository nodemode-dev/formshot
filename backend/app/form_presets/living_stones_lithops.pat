# Living stones, 12 cm across: pairs of fat leaves that look like split pebbles, brown and grey windows drawn over with dark veins, a slit across each
flowers_open = 0.12 # share with a yellow flower
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein win fl")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_win = 0
    q_fl = 0
    fl = 0
    for lay in range(2):
        s = 3331 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 0.62:
                    dx, dy = px - i - 0.5 - 0.45 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.45 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.36 + 0.16 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        rr = hypot(u * 1.05, v * 0.92) + 0.03 * noise(x, y, 0.5, 0.5, 3341)
                        slit = abs(v + 0.06 * sin(3 * u + 6 * rnd(a, b, s + 6)))
                        e = 0.98 - rr
                        zz = 0.55 * (1 - rr ** 4) ** 0.5 - 0.42 * smoothstep(slit, 0.16, 0.0)
                        w = smoothstep(slit, 0.12, 0.05)
                        k = 1 if rnd(a, b, s + 7) < flowers_open else 0
                        fl = 0
                        if k > 0 and q < 0.86:
                            g3 = abs(sin(th * 17))
                            if q > 0.9 - 0.22 * g3 ** 4 * 0 - 0.3 * (1 - g3) ** 2:
                                e = 0
                            zz = 0.62 + 0.1 * q - 0.1 * smoothstep(q, 0.2, 0.1)
                            fl, w = (1 if q > 0.2 else 2), smoothstep(g3, 0.35, 0.05) * smoothstep(q, 0.15, 0.4)
                        if e > 0:
                            z = 0.1 + 0.03 * lay + 0.7 * 0.03 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_win = smoothstep(rr, 0.8, 0.62) * smoothstep(slit, 0.1, 0.2)
                                q_fl = fl
    return best, me, ve, q_win, q_fl
veil = warp(worley(scale=34, bend=0.5, seed=3345).border, amount=0.015, freq=14, seed=3346)
marks = (0.16 - veil).smoothstep(0, 0.12)
gr   = rocks(size=0.03, smallest=0.004, seed=3347)
gc   = palette(id=gr.id, colors=[(0, "#a89a86"), (0.4, "#c0b49f"), (0.8, "#8f7d69"), (1, "#d2c9b8")], size=0.05, seed=3348)
f    = foliage()
r, s = tile_random(f.id, seed=3351).value, tile_random(f.id, seed=3352).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3353)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#9a9484", "#b5a08a", r), "#8f9a86", s.smoothstep(0.5, 0.8)), mix(mix("#7a5a44", "#93755c", s), "#4b3b34", marks * 0.8), f.win * (1 - f.fl.clamp()))
col  = mix(col, "#3b2d26", f.vein * 0.75) * (0.7 + 0.35 * f.h.smoothstep(0.1, 0.6)) * (0.72 + 0.5 * d.tone)
petal = mix(mix("#e2bd2f", "#f0dc78", d.tone), "#c98f1c", f.vein * 0.5)
col  = mix(mix(col, petal, f.fl.clamp()), "#d8851f", (f.fl - 1).clamp())
base = surface(albedo=mix(gc * (0.5 + 0.7 * d.tone), col, on), roughness=mix(0.92, 0.5 + 0.15 * d.tone, on), height=mix(0.42 * gr.height, f.h + 0.02 * d.height, on))
material(relief=0.11 * (0.5 + depth), tile_size=0.12, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
