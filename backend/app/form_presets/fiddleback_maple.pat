# Fiddleback maple, 36 cm across: violin-back ripples running straight across amber varnished grain
curl  = 0.65  # strength of the ripples
amber = 0.55  # colour of the old varnish
fib  = aniso_noise(scale=(230, 4), octaves=4, gain=0.7, seed=7392)

@pixel(units=1, out="wave")
def ripple(x, y):
    p = y * 26 + 0.7 * noise(x, y, 0.16, 0.3, 31) + 0.35 * noise(x, y, 0.05, 0.12, 32) + 1.2 * noise(x, y, 0.6, 0.6, 35)
    a = 0.65 + 0.5 * noise(x, y, 0.12, 0.09, 33)
    s = 0.5 + 0.5 * sin(p * 6.28319)
    return clamp(0.5 + (s * s - 0.4) * a, 0, 1)
wave = ripple().wave
slow = fbm(freq=3, octaves=5, gain=0.55, seed=4266)
line = warp(fib, amount=0.006, freq=8, octaves=2, seed=7116)
pale = ramp(0.55 * line + 0.45 * slow, [(0.2, "#c99a5e"), (0.8, "#ecd0a0")])
gold = ramp(0.55 * line + 0.45 * slow, [(0.2, "#9a5520"), (0.8, "#d08c3c")])
wood = mix(pale, gold, amber) * (1.1 - 0.55 * curl * (1 - wave))
material(relief=0.0008, tile_size=0.36, base=surface(albedo=wood, roughness=0.16 + 0.12 * curl * (1 - wave) + 0.05 * line, height=0.5 + 0.35 * wave * curl + 0.05 * line))
