# Pixie cup lichen, 8 cm across: tiny grey-green goblets standing in a crust of scales, their brims beaded with brown
brown = 0.5        # brown beads on the brim
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h id vein deep2")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_deep2 = 0
    for lay in range(2):
        s = 4251 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 24) % 6, (j + 24) % 6
                if rnd(a, b, s) < 0.85:
                    dx, dy = px - i - 0.5 - 0.8 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.8 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.3 + 0.38 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        wob = 1 + 0.06 * sin(th * 3 + 6 * rnd(a, b, s + 6)) + 0.05 * noise(x, y, 0.3, 0.3, 4255)
                        r1 = q / 0.92 / wob
                        bead = smoothstep(abs(r1 - 0.9), 0.12, 0.05) * smoothstep(abs(sin(th * 7 + 6 * rnd(a, b, s + 7))), 0.35, 0.8)
                        e = max((1 - r1) * 0.5, bead * 0.1 if r1 < 1.08 else 0)
                        w = bead * (1 if rnd(a, b, s + 8) < 0.3 + 0.9 * brown else 0)
                        zz = 0.55 * smoothstep(r1, 0.0, 0.92) - 0.3 * smoothstep(r1, 0.94, 1.05) + 0.12 * bead
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz + 0.3 * rnd(a, b, s + 8)
                            if z > best:
                                best, me, ve = z, 1 + a + 6 * b + 36 * lay, w
                                q_deep2 = r1
    return best, me, ve, q_deep2
sq   = colonies(size=0.035, levels=3, amount=0.9, lobes=1, edge=0.2, form="rosette", texture="granular", grain=0.012, seed=4265)
gr   = worley(scale=80, bend=0.5, seed=4266).border.smoothstep(0, 0.35)
f    = foliage()
r    = tile_random(f.id, seed=4271).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4273)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4274)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix("#8fa08a", "#c0cbb0", 0.6 * r + 0.4 * f.deep2) * (0.5 + 0.5 * f.deep2) * (0.8 + 0.25 * gr)
col  = mix(col, "#6b3a22", f.vein * 0.9) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix(mix("#4b4436", "#6f664f", g), mix("#7d8f76", "#aab898", sq.interior) * (0.6 + 0.6 * d.tone), sq.mask), col, on), roughness=mix(0.92, 0.8, on), height=mix(0.05 * g + 0.2 * sq.height * sq.mask + 0.04 * gr, f.h + 0.02 * d.height + 0.05 * gr, on))
material(relief=0.1 * (0.5 + depth), tile_size=0.08, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
