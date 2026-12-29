# Turkey tail fungus, 30 cm across: thin velvety fans stacked on a log, zoned in brown, rust, grey, blue and cream like a tail of feathers
zones = 7          # bands on each fan (4 to 11)
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein zone arc")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_zone = 0
    q_arc = 0
    for lay in range(4):
        s = 4291 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 1.5708 + 0.9 * (rnd(a, b, s + 3) - 0.5), 0.8 + 0.3 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.7
                        q = hypot(uu, v * 0.8)
                        th = atan2(v * 0.8, uu)
                        far = 1.42 + 0.07 * sin(5 * th + 6 * rnd(a, b, s + 6)) + 0.04 * sin(11 * th + 6 * rnd(a, b, s + 7))
                        rel = q / far
                        e = min(1 - rel, (1.5 - abs(th)) * q)
                        zo = rel + 0.012 * sin(9 * th) + 0.015 * noise(x, y, 0.3, 0.3, 4305)
                        zz = 0.45 * rel * 1.1 - 0.02 * cos(6.2832 * zo * zones) + 0.03 * sin(5 * th + 6 * rnd(a, b, s + 6)) * rel
                        w = 0
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_zone = zo
                                q_arc = th
    return best, me, ve, q_zone, q_arc
hair = fbm(freq=120, octaves=3, gain=0.8, seed=4306)
f    = foliage()
r    = tile_random(f.id, seed=4311).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4313)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4314)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(fract(f.zone * zones * 0.37 + 0.6 * r + 0.03 * hair), [(0, "#4a3426"), (0.16, "#6b4a30"), (0.2, "#8f6236"), (0.36, "#a87a48"), (0.4, "#6f6f70"), (0.54, "#8d9192"), (0.58, "#3f3a3a"), (0.72, "#5f5048"), (0.76, "#b0672f"), (0.9, "#8a4a28"), (1, "#c2a27a")])
col  = mix(col, "#c2cf98", f.vein * 0.0) * (0.4 + 0.65 * f.h.smoothstep(0.1, 1.1)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#e8dfc6", f.zone.smoothstep(0.9, 0.96)) * (0.85 + 0.25 * hair)
base = surface(albedo=mix(mix("#251c14", "#4a3a2a", g), col, on), roughness=mix(0.92, 0.78, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.012 * hair, on))
material(relief=0.07 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
