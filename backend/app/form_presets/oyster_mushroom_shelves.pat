# Oyster mushrooms, 40 cm across: smooth grey-blue shells in crowded tiers, pale at the lip, gills showing where one curls up
blue = 0.5         # from cream to slate blue
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein rel")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rel = 0
    for lay in range(3):
        s = 4441 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 1.0 * (rnd(a, b, s + 3) - 0.5), 0.72 + 0.4 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.62
                        q = hypot(uu, v * 0.78)
                        th = atan2(v * 0.78, uu)
                        far = 1.4 + 0.1 * sin(3 * th + 6 * rnd(a, b, s + 6)) + 0.05 * sin(7 * th + 6 * rnd(a, b, s + 7))
                        rel = q / far
                        e = min(1 - rel, (1.55 - abs(th)) * q)
                        zz = 0.55 * rel * (1 - 0.35 * rel) + 0.1 * sqrt(clamp(1 - rel, 0, 1)) - 0.16 * smoothstep(rel, 0.86, 1.0) + 0.07 * sin(3 * th + 6 * rnd(a, b, s + 6)) * rel
                        w = smoothstep(abs(sin(th * 26)), 0.35, 0.0) * smoothstep(rel, 0.6, 0.98) * (1 if rnd(a, b, s + 8) < 0.3 else 0.25)
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_rel = rel
    return best, me, ve, q_rel
f    = foliage()
r    = tile_random(f.id, seed=4461).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4463)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4464)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#b8a88c", "#8d867c", r), mix("#5f6b7a", "#8593a0", r), blue), "#e6dfcf", f.rel.smoothstep(0.45, 1.0) * 0.85)
col  = mix(col, "#8f8472", f.vein * 0.45) * (0.3 + 0.75 * f.h.smoothstep(0.1, 1.1)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2a2018", "#5a4734", g), col, on), roughness=mix(0.92, 0.42 + 0.14 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.11 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
