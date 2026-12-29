# Fern fronds with spores, 20 cm across: undersides of polypody fronds, long blunt lobes with two neat rows of orange-brown spore cushions
ripe = 0.6         # from yellow to rust-brown
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein dot")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_dot = 0
    dot = 0
    for lay in range(3):
        s = 3041 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.0 + 0.14 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.62 * min(1, 5 * q) * (1.03 - q) ** 0.45
                        av = abs(v)
                        k = q * 6 - 0.5 * av + 0.5 * (1 if v > 0 else 0)
                        g = (k - round(k)) / 6 * 2
                        half = 0.148 * smoothstep(av, wide, wide * 0.72) ** 0.5
                        e = max(half - abs(g), (0.045 - av) * 0.8)
                        w = max(smoothstep(av, 0.028, 0.01), 0.6 * smoothstep(abs(g), 0.016, 0.005))
                        o = av * 8.5
                        so = hypot((o - round(o)) / 8.5, abs(g) - 0.072)
                        if abs(g) > 0 and av > 0.08 and av < wide * 0.86:
                            dot = smoothstep(so, 0.048, 0.034)
                        else:
                            dot = 0
                        if av > wide:
                            e = min(e, 0)
                        zz = 0.09 * dot - 0.5 * abs(g) * abs(g)
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz + 0.12 * (rnd(a, b, s + 8) - 0.5) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_dot = dot
    return best, me, ve, q_dot
gr   = fbm(freq=110, octaves=3, gain=0.8, seed=3055)
f    = foliage()
r, s = tile_random(f.id, seed=3061).value, tile_random(f.id, seed=3062).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3063)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3064)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#5f8a3a"), (1, "#8fb457")]), mix(mix("#d8a52c", "#a3541f", (ripe + 0.5 * (s - 0.5)).clamp()), "#6b3418", gr.smoothstep(0.4, 0.75)), f.dot)
col  = mix(col, "#b9cc86", f.vein * 0.4) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.75)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#171d10", "#2f3a1c", g), col, on), roughness=mix(0.92, 0.6, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.05 * gr * f.dot, on))
material(relief=0.04 * (0.5 + depth), tile_size=0.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
