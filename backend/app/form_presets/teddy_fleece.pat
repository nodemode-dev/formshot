# Teddy fleece, 25 cm across: clumped curls of cream fibre, deep shadow between them
curl = 0.6         # tightness of the curls
c1   = worley(scale=26, bend=1, seed=1)
flow = vec2(fbm(freq=20, octaves=4, gain=0.6, seed=2) - 0.5, fbm(freq=20, octaves=4, gain=0.6, seed=3) - 0.5)
clump = warp((1 - c1.f1).clamp(), by=flow, amount=0.04 * curl)
swirl = 0.5 + 0.5 * sin(warp(c1.f1, by=flow, amount=0.05) * 26 + 6 * fbm(freq=30, octaves=4, gain=0.6, seed=4))
fib  = scratches(count=5000, length=(0.01, 0.04), width=0.0016, angle_spread=180, curve=1.0, profile="round", seed=5)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=6)
h    = 0.55 * clump + 0.15 * swirl + 0.3 * fib
wool = mix("#8a7456", "#f3e8d2", (1.1 * h + 0.2 * fuzz - 0.1).clamp())
material(relief=0.045, tile_size=0.25, base=surface(albedo=wool, roughness=0.96, height=h + 0.06 * fuzz))
