# Mackerel skin, 20 cm across: wavy ink bars on sea-green foil that slides through violet into a pearl belly
bars = 0.85        # strength of the bars
@pixel(units=1, out="bar belly back")
def sides(x, y):
    a = abs(x - 0.5) * 2
    v = y * 9 + 0.55 * sin(18 * a) * smoothstep(a, 0.05, 0.3) + 0.5 * noise(x, y, 0.16, 0.2, 1491)
    f = abs(v - floor(v) - 0.5) * 2
    w = 0.52 * smoothstep(a, 0.68, 0.45)
    return smoothstep(f, w + 0.06, w - 0.06), smoothstep(a, 0.66, 0.9), smoothstep(a, 0.12, 0.0)
s    = sides()
tiny = hex(count=(64, 64), gap=0.0008, bevel=0.004)
r    = tile_random(tiny.id, seed=1492).value
soft = fbm(freq=4, octaves=5, gain=0.55, seed=1493)
foil = ramp(soft + 0.25 * s.belly + 0.1 * (r - 0.5), [(0.25, "#1f7a72"), (0.45, "#3fb09a"), (0.6, "#8fb6c9"), (0.75, "#b9a6cf"), (0.9, "#e6d9c9")])
pearl = mix("#d9dcd9", "#f0eeea", r)
col  = mix(foil, pearl, s.belly)
col  = mix(col, "#1f2a38", max(s.bar, s.back * 0.7) * bars * (1 - s.belly)) * (0.85 + 0.2 * r)
material(relief=0.002, tile_size=0.2, base=surface(albedo=col, roughness=0.12 + 0.1 * r + 0.05 * soft, height=tiny.height * 0.4 + 0.5 * soft))
