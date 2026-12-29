# Rusty slate, 1.8 m across: grey layers stained with ochre and rust, riven
veins = 0.6        # strength of the veins
gloss = 0.34       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=7)
line = warp(aniso_noise(scale=(5, 14), octaves=6, gain=0.6, seed=23), amount=0.07, freq=4, octaves=4, seed=24).smoothstep(0.55, 0.8) * 0.7
split = warp(fbm(freq=5, octaves=7, gain=0.56, mode="ridged", seed=26), amount=0.05, freq=5, octaves=3, seed=27)
stone = palette(colors=[(0.0, "#5a544c"), (0.33, "#8a5a36"), (0.67, "#6e655a"), (1.0, "#a3703f")], size=0.22, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#3f3b38", (line * veins * 1.6).clamp())
material(relief=0.008, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.12 * d.tone).clamp(), height=0.5 + 0.12 * d.height + 0.55 * split))
