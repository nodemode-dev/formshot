# Wandering zebrina, 25 cm across: pointed fleshy leaves with two silver-frosted stripes on purple and green, sparkling as if dusted with sugar
silver = 0.6       # how bright the stripes are
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein stripe rel")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_stripe = 0
    q_rel = 0
    for lay in range(4):
        s = 3011 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 3.6 * (rnd(a, b, s + 3) - 0.5), 0.95 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.42 * sin(3.1416 * clamp(q, 0, 1) ** 0.62) ** 0.7
                        e = wide - abs(v)
                        rel = abs(v) / max(wide, 0.03)
                        stripe = smoothstep(abs(rel - 0.52 + 0.04 * noise(x, y, 0.3, 0.3, 3020)), 0.24, 0.17) * smoothstep(q, 1.0, 0.85) * smoothstep(q, 0.0, 0.08)
                        w = 0.5 * smoothstep(abs(v), 0.03, 0.01)
                        zz = 0.28 * abs(v) - 0.16 * u * u
                        if q > 0.995 or q < 0.01:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_stripe = stripe
                                q_rel = rel
    return best, me, ve, q_stripe, q_rel
f    = foliage()
r, s = tile_random(f.id, seed=3031).value, tile_random(f.id, seed=3032).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3033)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3034)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#4a2348", mix("#6d3466", "#3f5a3a", s), f.rel.smoothstep(0.1, 0.9) * (0.4 + 0.6 * r)), mix("#a3b3ad", "#d5ddd6", d.tone), f.stripe * (0.35 + 0.65 * silver))
col  = mix(col, "#8a4a7c", f.vein * 0.6) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1d1420", "#33223a", g), col, on), roughness=mix(0.92, 0.3 + 0.2 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.03 * (0.5 + depth), tile_size=0.25, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
