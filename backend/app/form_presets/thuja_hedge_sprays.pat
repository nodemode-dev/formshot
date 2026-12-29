# Thuja hedge, 40 cm across: flat ferny sprays of scale leaves, branch on branch on branch, standing on edge and overlapping like fans
bronze = 0.2       # bronze winter tips
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein tip")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_tip = 0
    for lay in range(5):
        s = 1371 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = -1.5708 + 1.5 * (rnd(a, b, s + 3) - 0.5), 0.95 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.5 * min(1, 5 * q) * (1.03 - q) ** 0.6
                        av = abs(v)
                        k = q * 8 - 3.4 * av + 0.5 * (1 if v > 0 else 0)
                        g = (k - round(k)) / 8
                        along = av * 1.25
                        j = along * 17 - 26 * abs(g)
                        g2 = abs(j - round(j)) / 17
                        twig = 0.055 * smoothstep(along, 0.0, 0.1) * min(1, 9 * max(wide - av, 0))
                        e = max(0.016 + 0.006 * sin(along * 180) - abs(g), min(twig - abs(g), 0.011 - g2 + 0.003 * sin(abs(g) * 300)))
                        e = min(e, wide - av) * 8
                        if av < 0.02:
                            e, w = 0.1, 0.5
                        zz = 0.12 * max(e, 0) - 0.05 * av
                        if e > 0:
                            z = 0.1 + 0.15 * lay + 0.7 * 0.15 * rnd(a, b, s + 9) + zz + 0.1 * (rnd(a, b, s + 8) - 0.5) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_tip = max(q, 1.7 * abs(v))
    return best, me, ve, q_tip
f    = foliage()
r, s = tile_random(f.id, seed=1401).value, tile_random(f.id, seed=1402).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1403)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1404)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#2c5426"), (0.5, "#44752f"), (1, "#6a9a40")]), mix("#8a6a35", "#a9853f", s), f.tip.smoothstep(0.6, 1) * bronze)
col  = mix(col, "#6b5a34", f.vein * 0.5) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.85)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1c1f14", "#322c1b", g), col, on), roughness=mix(0.92, 0.48 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.045 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
