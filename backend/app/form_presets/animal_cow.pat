# Cow print plush, 40 cm across: large black patches on white, short dense pile
pile  = 0.5        # height of the pile
n1   = warp(fbm(freq=4, octaves=4, gain=0.42, seed=1), amount=0.05, freq=6, octaves=3, seed=2)
col  = mix("#e8e3d8", "#36302f", n1.smoothstep(0.52, 0.54))
hair = aniso_noise(scale=(130, 60), octaves=4, gain=0.85, seed=6)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=7)
lie  = fbm(freq=5, octaves=5, gain=0.55, seed=8)
material(relief=0.01, tile_size=0.4, base=surface(albedo=col * (0.55 + 0.35 * hair + 0.3 * nap + 0.15 * lie), roughness=0.84, height=pile * (0.6 * hair + 0.35 * nap) + 0.3 * lie))
