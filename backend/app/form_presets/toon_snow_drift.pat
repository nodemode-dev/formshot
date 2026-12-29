# Toon snow, 2 m across: smooth lilac-shadowed mounds, pale blue hollows, a sprinkle of four-point sparkles
sparkle = 0.5      # number of sparkles
hill = warp(fbm(freq=3, octaves=2, gain=0.35, seed=1), amount=0.08, freq=3, octaves=1, seed=2)
lump = fbm(freq=8, octaves=2, gain=0.35, seed=3)
h    = 0.75 * hill + 0.25 * lump
@pixel(units=8, out="star")
def stars(x, y):
    best = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = (i + 8) % 8, (j + 8) % 8
            if rnd(u, v, 1) < sparkle * 0.6:
                dx, dy = abs(x - i - rnd(u, v, 2)), abs(y - j - rnd(u, v, 3))
                s = 0.1 + 0.12 * rnd(u, v, 4)
                best = max(best, smoothstep(sqrt(dx / s) + sqrt(dy / s), 1.0, 0.85))
    return best
s    = stars()
col  = ramp(h, [(0.2, "#a9b8e0"), (0.4, "#c6d2ee"), (0.52, "#dfe6f5"), (0.68, "#f1f3f7")])
material(relief=0.055, tile_size=2.0, base=surface(albedo=mix(col, "#f7f7f4", s), roughness=0.7 - 0.4 * s, height=h, emissive="#dfeaff" * s * 0.8))
