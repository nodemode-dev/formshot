# Zebrano veneer, 1 m across: tight dark stripes on straw, drifting a little, open pores and a satin finish
contrast = 0.7     # how dark the stripes are
drift = fbm(freq=2, octaves=4, gain=0.5, seed=1)
line = warp(aniso_noise(scale=(58, 1), octaves=3, gain=0.55, seed=2), amount=0.018, freq=2, octaves=3, seed=3)
thin = warp(aniso_noise(scale=(170, 2), octaves=3, gain=0.6, seed=4), amount=0.018, freq=2, octaves=3, seed=3)
pore = scratches(count=5000, length=(0.004, 0.02), width=0.0007, angle=90, angle_spread=3, seed=5)
band = (line + 0.25 * thin + 0.12 * drift).smoothstep(0.62, 0.74)
pale = mix("#b8925f", "#dcbd8c", 0.5 * thin + 0.5 * drift)
dark = mix("#4a2e1a", "#6e4a2c", thin)
wood = mix(mix(pale, dark, band * contrast), "#3a2415", pore * 0.55)
material(relief=0.0005, tile_size=1.0, base=surface(albedo=wood, roughness=0.4 + 0.1 * thin + 0.12 * pore, height=0.6 + 0.12 * thin - 0.4 * pore))
