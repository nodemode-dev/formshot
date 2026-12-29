# Horsetails, 40 cm across: jointed stems with whorls of thin green bristles at every joint, crossing like bottle brushes
stems = 0.6        # pale jointed stems
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein joint")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_joint = 0
    for lay in range(6):
        s = 4091 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = -1.5708 + 1.3 * (rnd(a, b, s + 3) - 0.5), 1.02 + 0.13 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.25 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        k = u * 5.5
                        j = round(k)
                        g = (k - j) / 5.5
                        av = abs(v)
                        ln = 0.42 * (1 - 0.5 * u * u) * (0.7 + 0.3 * rnd(j + 20, a + 5 * b, 4095))
                        rel = av / ln
                        out1 = g - 0.55 * av
                        fan = out1 * 44
                        hz = 0
                        e = 0
                        if av < ln:
                            for m2 in range(4):
                                sl = 0.25 + 0.27 * m2
                                dd = abs(g + 0.03 - sl * av * 0.9)
                                ee = 0.014 * (1.1 - rel) - dd * 0.8
                                if ee > e:
                                    e, zz = ee, 0.06 * (1 - rel) + 0.05 * (m2 % 2)
                        if av < 0.05 and abs(u) < 1:
                            e, w = 0.05, 1 + smoothstep(abs(g), 0.035, 0.015)
                            zz = 0.1 + 0.05 * sqrt(1 - av * av / 0.0025) + 0.02 * (w - 1)
                        if e > 0:
                            z = 0.1 + 0.13 * lay + 0.7 * 0.13 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_joint = (w - 1)
    return best, me, ve, q_joint
f    = foliage()
r, s = tile_random(f.id, seed=4111).value, tile_random(f.id, seed=4112).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4113)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4114)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#2f5a2a"), (0.6, "#4c8038"), (1, "#7aa84e")]), mix("#7f9a5a", "#b3bf84", s), f.vein.clamp() * stems)
col  = mix(col, "#8fae62", f.vein * 0.0) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.85)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#3a2c1c", f.joint.clamp() * 0.6)
base = surface(albedo=mix(mix("#1b1d12", "#35331d", g), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.045 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
