# Rose Portugal marble, 1.8 m across: soft rose with plum threads, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=77)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=91) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=92) - 0.5)
line = warp(fbm(freq=3, octaves=7, gain=0.52, mode="ridged", seed=93), by=flow, amount=0.4).smoothstep(0.72, 1)
stone = palette(colors=[(0.0, "#d3a598"), (0.33, "#e0b9ab"), (0.67, "#ebcdc0"), (1.0, "#c48f82")], size=0.22, speckle=0.3, seed=79) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#9a6a72", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
