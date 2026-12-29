# Bluebells, 50 cm across: violet-blue bells hanging in rows from arched stems over a tangle of long narrow leaves
bells = 0.6        # how many are in bloom
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(6):
        s = 5311 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.03 + 0.12 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.6 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.07 * min(1, 6 * q + 0.4) * min(1, 3 * (1.01 - q))
                        e = (wide - abs(v)) * 6
                        w = smoothstep(abs(v), 0.014, 0.005) * 0.6
                        zz = 1.1 * abs(v) - 0.1 * u * u
                        if e > 0:
                            z = 0.1 + 0.11 * lay + 0.7 * 0.11 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
    return best, me, ve
@pixel(units=4, out="h id vein")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(4):
        s = 5331 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 0.25 + 0.65 * bells:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 0.35 * (rnd(a, b, s + 3) - 0.5) + (0 if rnd(a, b, s + 10) < 0.5 else 3.1416 * 0), 0.95 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        arc = 0.34 * u * u
                        v = v - arc + 0.2
                        e = 0
                        if abs(v) < 0.02 and u < 0.9:
                            e, zz, w = 0.03, 0.04, 2
                        k = clamp(round((u + 0.55) / 0.27), 0, 5)
                        cu = -0.55 + 0.27 * k
                        du, dv = u - cu - 0.05, v - 0.02
                        bl = dv / 0.36
                        if bl > 0 and bl < 1:
                            wb = 0.075 + 0.055 * smoothstep(bl, 0, 0.35) + 0.09 * smoothstep(bl, 0.72, 1.0)
                            lobes = 0.86 + 0.14 * cos(du / 0.2 * 9)
                            if abs(du) < wb and bl < lobes:
                                rr = du / wb
                                e, zz = 0.1, 0.12 + 0.17 * sqrt(1 - rr * rr) - 0.05 * smoothstep(bl, 0.7, 1)
                                w = max(smoothstep(abs(rr), 0.16, 0.03) * 0.5, smoothstep(bl, 0.75, 1.0) * 0.4)
                        if e > 0:
                            z = 0.1 + 0.17 * lay + 0.7 * 0.17 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
    return best, me, ve
w    = flowers()
wr   = tile_random(w.id, seed=5345).value
gst  = (w.vein - 1).clamp()
f    = foliage()
r    = tile_random(f.id, seed=5351).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5353)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5354)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#2f5a26"), (0.6, "#4a7f34"), (1, "#7aa350")])
col  = mix(col, "#a9c47c", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.75)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1c1c10", "#3a3a20", g), col, on), roughness=mix(0.92, 0.35, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.07 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("bells", surface(albedo=mix(mix(ramp(wr, [(0, "#4f52b0"), (0.6, "#6a68c8"), (1, "#9a8ad8")]), "#c3bdf0", w.vein.clamp() * 0.6), "#5f5a7a", gst) * (0.75 + 0.35 * d.tone), roughness=0.5, height=0.45 + 0.7 * w.h), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
