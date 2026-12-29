# Virginia creeper in autumn, 90 cm across: five toothed leaflets to every leaf, crimson, scarlet and wine, hanging in curtains down a wall
fire = 0.6         # how red the wall is
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 1571 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 1.1 * (rnd(a, b, s + 3) - 0.5), 0.82 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.45
                        q = hypot(uu, v)
                        th = atan2(v, uu)
                        k = clamp(round(th / 0.72), -2, 2)
                        tt = th - 0.72 * k
                        far = 1.42 - 0.17 * abs(k) - 0.09 * k * k
                        lu, lv = q * cos(tt) / far, q * sin(tt)
                        wide = 0.29 * (1 - 0.12 * abs(k)) * sin(3.1416 * clamp(lu, 0, 1) ** 1.3) ** 0.9 + 0.03 * (lu * 9 - floor(lu * 9)) * smoothstep(lu, 0.3, 0.45)
                        e = wide - abs(lv)
                        kk = lu * 8 - 5 * abs(lv)
                        w = max(smoothstep(abs(lv), 0.028, 0.01), 0.55 * smoothstep(abs(kk - round(kk)), 0.12, 0.03))
                        if lu > 1 or lu < 0.08:
                            e = 0
                        if uu < 0.05 and abs(v) < 0.02 and u > -1:
                            e, w = 0.05, 1
                        zz = 0.02 * k - 0.18 * abs(lv)
                        if e > 0:
                            z = 0.1 + 0.25 * lay + 0.7 * 0.25 * rnd(a, b, s + 9) + zz + -0.08 * q
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
    return best, me, ve
f    = foliage()
r, s = tile_random(f.id, seed=1601).value, tile_random(f.id, seed=1602).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1603)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1604)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp((0.75 * r + 0.25 * s + 0.35 * (fire - 0.6)).clamp(), [(0, "#6f8038"), (0.12, "#b0752c"), (0.3, "#c0442a"), (0.6, "#a8232a"), (0.85, "#7d1c2c"), (1, "#5a1a2e")])
col  = mix(col, "#e0a276", f.vein * 0.35) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2a2320", "#5b4c42", g), col, on), roughness=mix(0.92, 0.38 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.06 * (0.5 + depth), tile_size=0.9, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
