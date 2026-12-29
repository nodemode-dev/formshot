# Wasp bands, 1.2 cm across: lacquered yellow rings with black scalloped edges and paired dots, each ring sliding under the last
gloss = 0.7        # lacquer gloss
@pixel(units=1, out="height ink band dot")
def rings_(x, y):
    v = y * 4 + 0.5
    j = floor(v)
    b = v - j
    c = x * 3
    p = abs(c - floor(c) - 0.5) * 2
    edge = 0.2 + 0.3 * smoothstep(p, 0.42, 0.0) + 0.06 * (1 - p) + 0.01 * noise(x, y, 0.05, 0.05, 1881)
    ink = smoothstep(b, edge + 0.015, edge - 0.015)
    d = hypot((p - 0.62) * 0.95, (b - 0.6) * 1.35)
    dot = smoothstep(d, 0.135, 0.105)
    h = 0.35 + 0.45 * sqrt(sin(3.14159 * clamp(b * 0.75 + 0.2, 0, 1))) - 0.6 * smoothstep(b, 0.955, 1.0)
    return h, max(ink, dot), b, dot
r_   = rings_()
fine = fbm(freq=70, octaves=5, gain=0.8, seed=1891)
hair = scratches(count=600, length=(0.02, 0.05), width=0.0016, angle=90, angle_spread=50, curve=0.5, seed=1892)
soft = fbm(freq=3, octaves=4, gain=0.5, seed=1893)
yel  = mix("#e0a81c", "#f3cf38", 0.5 * soft + 0.4 * fine)
col  = mix(yel, mix("#232022", "#3a3536", fine), r_.ink)
col  = mix(col, "#8a5a2a", r_.band.smoothstep(0.9, 0.96) * 0.8)
material(relief=0.07, tile_size=0.012, base=surface(albedo=mix(col, "#e0cf9a", hair * 0.35), roughness=0.5 - 0.4 * gloss + 0.12 * fine + 0.2 * hair, height=r_.height + 0.02 * fine + 0.05 * hair))
