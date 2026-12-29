# Streaky cathedral glass, 30 cm across: rolled art glass with a hammered face, violet and rose streaks stirred through clear, wispy white
streak = 0.5       # strength of the streaks
gloss = 0.5        # how glossy it is
a    = warp(aniso_noise(scale=(5, 18), octaves=4, gain=0.6, seed=839), amount=0.22, freq=2, octaves=3, seed=850)
b    = warp(aniso_noise(scale=(4, 26), octaves=4, gain=0.65, seed=857), amount=0.2, freq=3, octaves=3, seed=866)
w    = worley(scale=30, jitter=0.9, bend=0.2, seed=874)
ham  = (1 - w.f1 * 1.2).clamp()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=885)
lum  = 0.5 + (0.9 * streak + 0.2) * 1.8 * (a - 0.5)
material(relief=0.007, tile_size=0.3, base=surface(albedo=mix(mix(ramp(lum, [(0.05, "#4a2a78"), (0.35, "#8a58ae"), (0.6, "#c79fd0"), (0.9, "#e9d9e8")]), "#d9718f", b.smoothstep(0.55, 0.75) * streak), "#f0ecee", b.smoothstep(0.42, 0.25) * streak * 0.8),
    roughness=((0.05 + 0.05 * soft) * (1.5 - gloss)).clamp(0.02, 1), height=0.7 * ham + 0.12 * soft))
