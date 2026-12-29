# Beech mast, 30 cm across: bristly husks burst into four like brown stars, shiny three-cornered nuts and copper leaves of last autumn
nuts = 0.6         # loose nuts
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 5521 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.85 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.5 * sin(3.1416 * clamp(q, 0, 1) ** 0.9) ** 0.75
                        e = (wide - abs(v))
                        k = q * 8 - abs(v) * 7
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.17 * lay + 0.7 * 0.17 * rnd(a, b, s + 9) + zz + 0.05 * (0.5 - abs(k - round(k))) + 0.12 * (rnd(a, b, s + 8) - 0.4) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
    return best, me, ve
@pixel(units=5, out="h id vein")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    ty = 0
    for lay in range(2):
        s = 5541 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 0.42:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.62 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        ty = 1 if rnd(a, b, s + 10) < 0.5 else 0
                        if ty > 0:
                            tt = th - 1.5708 * round(th / 1.5708)
                            lu, lv = q * cos(tt), q * sin(tt)
                            e = 0.36 * sin(3.1416 * clamp(0.12 + 0.86 * lu, 0, 1) ** 0.95) ** 0.7 - abs(lv)
                            if lu > 1:
                                e = 0
                            inn = smoothstep(e, 0.07, 0.11) * smoothstep(lu, 0.95, 0.8)
                            zz = 0.3 * lu * lu + 0.13 * smoothstep(e, 0.11, 0.04) + 0.05 * abs(sin(lu * 40) * sin(lv * 40)) * (1 - inn)
                            w = inn
                        else:
                            r3 = q * 1.7
                            t3 = th - 2.0944 * round(th / 2.0944)
                            e = 0.62 - r3 * (0.62 + 0.38 * cos(t3) ** 2 * 0 + 0.55 * cos(t3)) * 0.75 - 0.0
                            zz = 0.36 * clamp(e, 0, 0.62) * (1 + 0.35 * smoothstep(abs(sin(1.5 * th)), 0.25, 0.0)) + 0.12
                            w = 2
                            if rnd(a, b, s + 11) > nuts:
                                e = 0
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
    return best, me, ve
w    = flowers()
wr   = tile_random(w.id, seed=5555).value
br   = fbm(freq=70, octaves=3, gain=0.8, seed=5556)
f    = foliage()
r    = tile_random(f.id, seed=5561).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5563)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5564)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#6b3f22"), (0.4, "#9a6034"), (0.75, "#b98150"), (1, "#7a5234")])
col  = mix(col, "#d3a878", f.vein * 0.35) * (0.4 + 0.65 * f.h.smoothstep(0.1, 0.75)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#221912", "#43301f", g), col, on), roughness=mix(0.92, 0.6, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.065 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("mast", surface(albedo=mix(mix(mix("#6b4a2c", "#a37c4e", br), mix("#c9a878", "#e0c79c", d.tone), w.vein.clamp()), mix("#5a2c16", "#8f4e26", wr), (w.vein - 1).clamp()) * (0.7 + 0.45 * d.tone), roughness=mix(0.85, 0.25, (w.vein - 1).clamp()), height=0.55 + 0.75 * w.h + 0.03 * br), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
