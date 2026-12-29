# Rex begonia leaves, 40 cm across: lopsided leaves painted in zones: dark star, silver band, wine-red rim, all pimpled and softly hairy
silver = 0.55      # width of the silver band
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein zone")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_zone = 0
    for lay in range(3):
        s = 2451 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.84 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        th = atan2(v, u + 0.35)
                        q = hypot(u + 0.35, v)
                        far = (1.02 + 0.33 * cos(th) + 0.16 * sin(th)) * (1 - 0.55 * smoothstep(abs(th), 2.75, 3.14)) + 0.045 * abs(sin(4.5 * th)) + 0.015 * sin(31 * th)
                        rel = q / far
                        e = (1 - rel) * far
                        k = 4.0 * th / 3.1416
                        g = abs(k - round(k))
                        w = smoothstep(g * q, 0.05, 0.012) * smoothstep(rel, 1.0, 0.6)
                        zone = rel + 0.2 * (0.5 - g) - 0.1 + 0.05 * noise(x, y, 0.14, 0.14, 2460)
                        zz = 0.12 * g - 0.25 * rel * rel
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_zone = zone
    return best, me, ve, q_zone
bump = worley(scale=60, bend=0.3, seed=2465)
f    = foliage()
r, s = tile_random(f.id, seed=2471).value, tile_random(f.id, seed=2472).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2473)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2474)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix(mix("#33242c", "#4c2d3a", s), "#3f5a40", f.zone.smoothstep(0.22, 0.34) * 0.5), mix("#86a08e", "#bccbbd", bump.border.smoothstep(0, 0.4)), f.zone.smoothstep(0.56 - 0.4 * silver, 0.62 - 0.4 * silver)), mix(mix("#3c5a34", "#5a3a34", s), mix("#6a2236", "#8c3450", r), f.zone.smoothstep(0.78, 0.86)), f.zone.smoothstep(0.5, 0.58))
col  = mix(col, "#4a2a34", f.vein * 0.7) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1d1a16", "#352b22", g), col, on), roughness=mix(0.92, 0.4 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.03 * bump.border.smoothstep(0, 0.4), on))
material(relief=0.05 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
