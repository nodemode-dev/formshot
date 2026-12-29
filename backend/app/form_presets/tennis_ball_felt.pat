# Tennis ball felt, 8 cm across: fuzzy yellow-green nap brushed every way, pale rubber seam curving through, balled lint
fuzz = 0.6         # how fluffy the felt is
depth = 0.5        # depth of the relief
@pixel(units=2, out="d")
def seam(x, y):
    d = x - 1 - 0.42 * sin(3.1416 * y) - 0.09 * sin(9.4248 * y)
    d -= 2 * round(d / 2)
    return abs(d) / sqrt(1 + (0.42 * 3.1416 * cos(3.1416 * y) + 0.85 * cos(9.4248 * y)) ** 2)
s    = seam()
a    = scratches(count=5000, length=(0.02, 0.07), width=0.0034, angle_spread=180, curve=1, seed=247)
b    = scratches(count=5000, length=(0.02, 0.08), width=0.0022, angle_spread=180, curve=1, seed=256)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=264)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=275)
lump = warp(fbm(freq=16, octaves=5, gain=0.7, seed=282), amount=0.02, seed=291)
edge = warp(s.d, amount=0.012, freq=24, octaves=3, seed=299)
sm   = edge.smoothstep(0.075, 0.045)
material(relief=0.035, tile_size=0.08, base=surface(albedo=mix(ramp(0.4 * a + 0.3 * b + 0.45 * lump, [(0.1, "#95a01f"), (0.45, "#c6d236"), (0.9, "#e4ec84")]), mix("#dcdccd", "#f0f0e6", soft), sm),
    roughness=mix(0.95, 0.55 + 0.1 * fine, sm), height=(mix(0.3 + fuzz * (0.35 * lump + 0.25 * a + 0.2 * b), 0.18 + 0.05 * soft, sm)) * (0.4 + 1.2 * depth)))
