# Maize field, 1.2 m across: long arching corn leaves with white midribs and wavy edges, crossing over each other in deep green shade
dry = 0.15         # leaves drying at the tips
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein q")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_q = 0
    tp = 0
    for lay in range(6):
        s = 5091 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.03 + 0.12 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.7 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wv = sin(u * 15 + 6 * rnd(a, b, s + 6) + (1.6 if v > 0 else 0))
                        wide = 0.15 * min(1, 7 * q + 0.35) * min(1, 2.0 * (1.01 - q)) ** 0.8 * (1 + 0.16 * wv)
                        av = abs(v)
                        e = (wide - av) * 3
                        w = max(smoothstep(av, 0.02, 0.008), 0.22 * smoothstep(abs(sin(v * 170)), 0.5, 0.1))
                        zz = 0.75 * av + 0.35 * wv * av - 0.22 * u * u
                        tp = q
                        if e > 0:
                            z = 0.1 + 0.15 * lay + 0.7 * 0.15 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_q = tp
    return best, me, ve, q_q
f    = foliage()
r, s = tile_random(f.id, seed=5111).value, tile_random(f.id, seed=5112).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5113)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5114)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#2f5f24"), (0.5, "#4a8430"), (1, "#7aa845")]), "#b59a5a", (f.q * 1.6 - 1.3 + dry * 1.5 + 0.4 * (s - 0.5)).clamp())
col  = mix(col, "#dfe6c0", f.vein * 0.6) * (0.28 + 0.77 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#161a0f", "#2f331a", g), col, on), roughness=mix(0.92, 0.4 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.13 * (0.5 + depth), tile_size=1.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
