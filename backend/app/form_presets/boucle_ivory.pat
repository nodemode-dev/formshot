# Ivory boucle, 15 cm across: tangled loops of thick and thin yarn, small holes, a matt woolly glow
def loops(n, size, seed):
    return scratches(count=n, length=(0.05, 0.12), width=size, angle_spread=180, curve=1.0, depth=(0.45, 1), profile="round", seed=seed)
a, b, c = loops(420, 0.017, 1), loops(420, 0.014, 2), loops(500, 0.011, 3)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=4)
soft = fbm(freq=10, octaves=4, gain=0.5, seed=5)
nubs = 0.5         # size of the loops
h    = max(max(0.65 * a + 0.35 * a.smoothstep(0, 0.1), 0.72 * b + 0.12 * b.smoothstep(0, 0.1)), 0.6 * c)
tw   = fbm(freq=60, octaves=3, gain=0.7, mode="ridged", seed=6)
col  = mix("#8f8168", "#f5eedd", (0.75 * h + 0.15 * fuzz + 0.15 * tw).clamp())
material(relief=0.045, tile_size=0.15, base=surface(albedo=col, roughness=0.95, height=(0.6 + 0.6 * nubs) * h * 0.85 + 0.05 * tw + 0.05 * fuzz + 0.08 * soft))
