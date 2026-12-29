# Spruce branches, 50 cm across: bottle-brush twigs with stiff four-sided needles all round, blue-green with lighter soft tips
tips = 0.5         # pale new tips
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein q")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_q = 0
    for lay in range(5):
        s = 5461 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.02 + 0.13 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.35 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        av = abs(v)
                        ln = 0.21 * min(1, 4 * q + 0.3) * smoothstep(q, 1.03, 0.88)
                        e = 0
                        for k in range(3):
                            sl = 1.1 + 0.9 * k
                            t = (q - av / sl * 0.5) * 30 + 0.33 * k + (0.5 if v > 0 else 0)
                            g = abs(t - round(t)) / 30 * 2
                            far = ln * (1 - 0.22 * k) * (0.8 + 0.25 * rnd(round(t) + 40, a + 5 * b, 5475 + k))
                            ee = min(0.0135 - g * 0.75, (far - av) * 0.25)
                            if ee > 0:
                                e, zz, w = ee * 5, 0.06 + 0.075 * k - 0.35 * av + 0.12 * (0.01 - g) * 5, smoothstep(g, 0.007, 0.002)
                        if av < 0.016 and q < 0.97:
                            e, w, zz = max(e, 0.03), 0, max(zz, 0.1)
                        if e > 0:
                            z = 0.1 + 0.17 * lay + 0.7 * 0.17 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_q = q
    return best, me, ve, q_q
f    = foliage()
r, s = tile_random(f.id, seed=5481).value, tile_random(f.id, seed=5482).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5483)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5484)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#1f4034"), (0.6, "#315a44"), (1, "#4a7a5c")]), "#9dbd6a", (f.q.smoothstep(0.62, 0.98) * tips * (0.5 + s)).clamp())
col  = mix(col, "#8fae94", f.vein * 0.4) * (0.3 + 0.75 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#17170f", "#33291a", g), col, on), roughness=mix(0.92, 0.4, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.06 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
