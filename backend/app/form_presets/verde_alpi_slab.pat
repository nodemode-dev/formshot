# Green Alpi marble, 1.8 m across: dark green torn open and healed with broad white seams, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=47)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=61) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=62) - 0.5)
net  = warp(worley(scale=2, bend=0.9, seed=163).border, by=flow, amount=0.3)
thin = warp(worley(scale=6, bend=0.8, seed=164).border, by=flow, amount=0.12)
line = max((0.09 - net).smoothstep(0, 0.09), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=65).smoothstep(0.32, 0.6)
stone = palette(colors=[(0.0, "#1c342b"), (0.33, "#254438"), (0.67, "#315545"), (1.0, "#1a2f28")], size=0.22, speckle=0.3, seed=49) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#a9c7b4", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
