# Hydrangea, 50 cm across: round heads crowded with four-petalled florets, blue running into lilac and pink, big toothed leaves between
pink = 0.4         # from blue to pink
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain

@helper
def dome(px, py):
    best, who = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(px / 6) + m - 1, floor(py / 6) + n - 1
            a, b = (i + 2) % 2, (j + 2) % 2
            r = hypot(px - 6 * (i + 0.4 + 0.2 * rnd(a, b, 1901) + 0.25 * (b % 2)), py - 6 * (j + 0.4 + 0.2 * rnd(a, b, 1902))) / (2.75 + 0.5 * rnd(a, b, 1903))
            if r < 1:
                k = sqrt(1 - r * r) + 0.2 * rnd(a, b, 1904)
                if k > best:
                    best, who = k, 1 + a + 2 * b
    return best, who
@pixel(units=12, out="h id vein dome who")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    q_dome = 0
    q_who = 0
    for lay in range(2):
        s = 1911 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 48) % 12, (j + 48) % 12
                hd, hw = dome(px - 0.37 * lay * 1 + 0 * m - (px - i - 0.5), py - (py - j - 0.5))
                if rnd(a, b, s) < (1 if hd > 0.12 else 0):
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.82 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        tt = atan2(v, u)
                        tt = tt - 1.5708 * round(tt / 1.5708)
                        lu, lv = q * cos(tt), q * sin(tt)
                        e = 0.4 * sin(3.1416 * clamp(0.12 + 0.88 * lu, 0, 1)) ** 0.6 - abs(lv)
                        w = smoothstep(abs(lv), 0.04, 0.01) * 0.5
                        zz = 0.22 * lu - 0.3 * abs(lv) * lu
                        if q < 0.13:
                            e, w, zz = 0.2, 1, 0.12
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz + 1.9 * hd
                            if z > best:
                                best, me, ve = z, 1 + a + 12 * b + 144 * lay, w
                                q_dome = hd
                                q_who = hw
    return best, me, ve, q_dome, q_who
w    = flowers()
head = tile_random(w.who, seed=1925).value
wr, ws = tile_random(w.id, seed=1920).value, tile_random(w.id, seed=1921).value
@pixel(units=3, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 1931 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.9 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.55 * sin(3.1416 * clamp(q, 0, 1) ** 0.85) ** 0.7
                        e = (wide - abs(v)) + 0.03 * abs(sin(q * 70))
                        k = q * 7 - abs(v) * 5
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
    return best, me, ve
f    = foliage()
r    = tile_random(f.id, seed=1951).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1953)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1954)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#2f5a26"), (0.6, "#4b7c34"), (1, "#7ba34c")])
col  = mix(col, "#c2cf98", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.5 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.12 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("florets", surface(albedo=mix(mix(ramp((0.55 * head + 0.25 * wr + pink * 0.6 - 0.15).clamp(), [(0, "#5a7fc4"), (0.35, "#8a92d6"), (0.65, "#b98ed0"), (1, "#d98ab4")]), "#e9e6ea", 0.35 * ws), "#4a5a9a", w.vein * 0.6) * (0.45 + 0.55 * w.dome.smoothstep(0.1, 0.9)), roughness=0.5, height=0.25 + 0.42 * w.h), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
