# Green slate, 1.8 m across: green-grey layers split by hand, riven
veins = 0.6        # strength of the veins
gloss = 0.34       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=47)
line = warp(aniso_noise(scale=(9, 9), octaves=6, gain=0.6, seed=63), amount=0.07, freq=4, octaves=4, seed=64).smoothstep(0.55, 0.8) * 0.7
split = warp(fbm(freq=9, octaves=6, gain=0.6, mode="ridged", seed=66), amount=0.05, freq=5, octaves=3, seed=67)
stone = palette(colors=[(0.0, "#4d5b50"), (0.33, "#5e6d60"), (0.67, "#6f7c6c"), (1.0, "#414d45")], size=0.22, speckle=0.3, seed=49) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#8d8a6a", (line * veins * 1.6).clamp())
material(relief=0.008, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.12 * d.tone).clamp(), height=0.5 + 0.12 * d.height + 0.55 * split))
