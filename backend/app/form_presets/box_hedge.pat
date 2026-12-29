# Clipped box hedge, 25 cm across: tiny round leathery leaves in crossed pairs, shoot beside shoot, pale new tips over dark old growth
tips = 0.5         # pale new tips
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=7, out="h id vein young edge")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_young = 0
    q_edge = 0
    ring = 0
    for lay in range(2):
        s = 1221 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 28) % 7, (j + 28) % 7
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.82 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(3):
                            tt = th + 0.7854 * k
                            tt = tt - 1.5708 * round(tt / 1.5708)
                            lu, lv = q * cos(tt), q * sin(tt)
                            c0 = 0.62 - 0.21 * k
                            a0, b0 = (lu - c0) / (0.36 - 0.09 * k), lv / (0.27 - 0.06 * k)
                            ee = 1 - a0 * a0 - b0 * b0
                            if ee > 0:
                                e, w, zz = ee, smoothstep(abs(lv), 0.035, 0.012), 0.1 * k + 0.05 * ee
                                ring = k
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 7 * b + 49 * lay, w
                                q_young = ring / 2
                                q_edge = smoothstep(e, 0.25, 0)
    return best, me, ve, q_young, q_edge
f    = foliage()
r, s = tile_random(f.id, seed=1251).value, tile_random(f.id, seed=1252).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=1253)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=1254)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(0.7 * r + 0.3 * d.tint, [(0, "#2b4a22"), (0.5, "#3f662c"), (1, "#587f36")]), mix("#8fae4c", "#b5c96a", d.tint), f.young * tips * (0.4 + 0.8 * s).clamp())
col  = mix(col, "#b5c985", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.7)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#a9b777", f.edge * 0.25)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.3 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.05 * (0.5 + depth), tile_size=0.25, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
