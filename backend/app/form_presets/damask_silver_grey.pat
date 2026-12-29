# Woven damask, 50 cm across: mirrored leaves and buds, shiny satin figure on a dull ground
shine = 0.6        # contrast between figure and ground
@pixel(units=2, out="fig")
def leafwork(x, y):
    best = -1
    for k in range(2):
        px = x - 0.5 - k
        px = abs(px - 2 * round(px / 2))
        py = y - 0.5 - k
        py = py - 2 * round(py / 2)
        best = max(best, 0.026 - abs(px - 0.36 * (1 - abs(py)) * (1 + 0.35 * cos(9.4248 * py))))
        for cy, r0, n in ((0.28, 0.17, 4), (-0.24, 0.13, 3), (0.68, 0.08, 3)):
            r, a = hypot(px, py - cy), atan2(px, py - cy)
            best = max(best, r0 * (0.72 + 0.28 * cos(2 * n * a)) - r)
        for cy, cx, t, s in ((0.02, 0.24, 0.9, 0.16), (-0.5, 0.2, -0.7, 0.18), (0.5, 0.27, 0.4, 0.13)):
            u, v = (px - cx) * cos(t) + (py - cy) * sin(t), (py - cy) * cos(t) - (px - cx) * sin(t)
            if abs(u) < s:
                best = max(best, 0.4 * s * (1 - (u / s) ** 2) - abs(v) - 0.012 * (abs(v) < 0.006))
    return smoothstep(best, 0, 0.01)
fig  = repeat(leafwork().fig, count=2)
a    = aniso_noise(scale=(30, 512), octaves=3, gain=0.8, seed=1)
b    = aniso_noise(scale=(512, 30), octaves=3, gain=0.8, seed=2)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=3)
col  = mix("#a9a9a6" * (0.75 + 0.4 * a), "#cfcecb" * (0.75 + 0.4 * b), fig)
material(relief=0.002, tile_size=0.5, base=surface(albedo=col, roughness=(0.72 - 0.42 * shine * fig + 0.12 * a + 0.08 * soft).clamp(), height=0.3 + 0.35 * fig + 0.2 * mix(a, b, fig)))
