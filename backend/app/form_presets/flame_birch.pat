# Flame birch, 70 cm across: broad tongues of light licking across pinkish grain like a fire
flame = 0.6  # contrast of the flames
fib  = aniso_noise(scale=(220, 5), octaves=4, gain=0.7, seed=3798)

@pixel(units=1, out="lick")
def fire(x, y):
    p = y * 7 + 0.9 * noise(x, y, 0.22, 0.4, 41) + 1.5 * x * 0 + 0.5 * fbm(x, y, 0.09, 0.16, 42, 4)
    k = p - floor(p)
    a = smoothstep(k, 0, 0.75) * (1 - smoothstep(k, 0.78, 1))
    return clamp(a * (0.75 + 0.6 * noise(x, y, 0.13, 0.3, 43)) + 0.25 * fbm(x, y, 0.03, 0.05, 44, 4), 0, 1)
lick = fire().lick
line = warp(fib, amount=0.012, freq=5, octaves=3, seed=1100)
rust = fbm(freq=3, octaves=5, gain=0.6, seed=8762)
wood = mix(ramp(line, [(0.2, "#b3754e"), (0.8, "#cf9a70")]), ramp(line, [(0.2, "#e2b78e"), (0.8, "#f0d6b4")]), (lick * (0.4 + flame)).clamp()) * (0.86 + 0.24 * rust)
material(relief=0.001, tile_size=0.7, base=surface(albedo=wood, roughness=0.34 - 0.14 * lick + 0.05 * line, height=0.5 + 0.25 * lick * flame + 0.08 * line))
