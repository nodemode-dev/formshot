# Giraffe print plush, 40 cm across: brown plates parted by cream lines, short dense pile
pile  = 0.5        # height of the pile
w    = worley(scale=8, bend=0.35, seed=1)
r    = tile_random(w.id, seed=2).value
col  = mix("#e0c79a", mix("#7d4a24", "#a5672f", r), w.border.smoothstep(0.07, 0.12))
hair = aniso_noise(scale=(130, 60), octaves=4, gain=0.85, seed=6)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=7)
lie  = fbm(freq=5, octaves=5, gain=0.55, seed=8)
material(relief=0.01, tile_size=0.4, base=surface(albedo=col * (0.55 + 0.35 * hair + 0.3 * nap + 0.15 * lie), roughness=0.84, height=pile * (0.6 * hair + 0.35 * nap) + 0.3 * lie))
