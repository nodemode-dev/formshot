# Nasturtiums, 50 cm across: round leaves like little parasols with pale veins raying from the middle, flame-orange flowers pushing through
blooms = 0.45      # how many flowers
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(4):
        s = 5361 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.5 + 0.42 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        u = u + 0.16
                        q = hypot(u, v)
                        th = atan2(v, u)
                        far = 0.9 + 0.12 * cos(th) + 0.025 * sin(9 * th)
                        rel = q / far
                        e = 1 - rel
                        k = th * 9 / 6.2832 + 0.05
                        g = abs(k - round(k)) * q * 0.7
                        fork = abs(abs(k - round(k)) - 0.22 * smoothstep(rel, 0.55, 1.0)) * q * 0.7
                        w = max(smoothstep(g, 0.03, 0.01) * smoothstep(rel, 0.95, 0.5), 0.7 * smoothstep(fork, 0.018, 0.006) * smoothstep(rel, 0.55, 0.62))
                        w = max(w, smoothstep(q, 0.09, 0.05))
                        zz = 0.13 * rel * rel - 0.03 * w + 0.04 * sin(5 * th + 6 * rnd(a, b, s + 6)) * rel
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz + 0.12 * (rnd(a, b, s + 8) - 0.5) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
    return best, me, ve
@pixel(units=4, out="h id vein")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(1):
        s = 5381 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 0.15 + 0.7 * blooms:
                    dx, dy = px - i - 0.5 - 0.9 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.9 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.52 + 0.14 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(2):
                            n1 = 5
                            tt = (th + 0.6283 * k) / 1.2566
                            ta = (tt - round(tt)) * 1.2566
                            lu, lv = q * cos(ta), q * sin(ta)
                            ee = 0.44 * sin(3.1416 * clamp(0.02 + lu * 0.96, 0, 1) ** 1.5) ** 0.6 + 0.05 - abs(lv) + 0.03 * noise(x, y, 0.1, 0.1, 5395)
                            if ee > 0 and lu < 1 and lu > 0 and k < 1:
                                e, zz = ee, 0.3 * lu - 0.12 * lu * lu + 0.05 * sin(ta * 11 + 6 * rnd(a, b, s + 6)) * lu
                                w = smoothstep(abs(sin(ta * 13)), 0.4, 0.1) * smoothstep(q, 0.7, 0.35)
                        if q < 0.13:
                            w = 2
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
    return best, me, ve
w    = flowers()
wr   = tile_random(w.id, seed=5396).value
f    = foliage()
r    = tile_random(f.id, seed=5401).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5403)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5404)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#3f7034"), (0.5, "#5d9342"), (1, "#8fba5e")])
col  = mix(col, "#d5e2ae", f.vein * 0.75) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.06 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("flowers", surface(albedo=mix(mix(ramp(wr, [(0, "#d8481a"), (0.5, "#e8762a"), (1, "#edaa2e")]), "#8f1f16", w.vein.clamp() * 0.75), "#d8a52a", (w.vein - 1).clamp()) * (0.8 + 0.3 * d.tone), roughness=0.48, height=0.72 + 0.6 * w.h), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
