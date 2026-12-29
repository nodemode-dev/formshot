# Sodalite, 1.8 m across: royal blue broken by white, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=87)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=101) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=102) - 0.5)
net  = warp(worley(scale=9, bend=0.7, seed=103).border, by=flow, amount=0.1)
thin = warp(worley(scale=26, bend=0.7, seed=104).border, by=flow, amount=0.05)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=105).smoothstep(0.32, 0.6)
stone = palette(colors=[(0.0, "#1f2f66"), (0.33, "#2f4386"), (0.67, "#4a60a3"), (1.0, "#182450")], size=0.22, speckle=0.3, seed=89) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#d6d3cb", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
