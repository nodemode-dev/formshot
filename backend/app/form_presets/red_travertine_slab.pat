# Red travertine, 1.8 m across: brick-red beds with open pores, polished
veins = 0.6        # strength of the beds
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=37)
beds = warp(aniso_noise(scale=(3, 16), octaves=6, gain=0.62, seed=53), amount=0.03, freq=5, octaves=4, seed=54)
line = beds.smoothstep(0.52, 0.8) * 0.6
stone = palette(colors=[(0.0, "#9a5a3f"), (0.33, "#b06d4d"), (0.67, "#c48662"), (1.0, "#84492f")], size=0.22, speckle=0.3, seed=39) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#e0bd98", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height - 0.5 * fbm(freq=40, octaves=5, gain=0.7, seed=58).smoothstep(0.62, 0.72) * beds.smoothstep(0.5, 0.7)))
