# Blue Bahia granite, 1.8 m across: cobalt clouds and cream drifts, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=7)
line = warp(fbm(freq=5, octaves=9, gain=0.66, seed=23), amount=0.06, freq=4, octaves=4, seed=24).smoothstep(0.56, 0.78) * 0.8
stone = palette(colors=[(0.0, "#2b4c80"), (0.33, "#4470a8"), (0.67, "#6d95c4"), (1.0, "#1f3560")], size=0.22, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d9d3c0", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
