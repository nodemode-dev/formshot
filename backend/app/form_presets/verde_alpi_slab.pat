# Green Alpi marble, 1.8 m across: dark green crushed and healed with white, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
net  = warp(worley(scale=6, bend=0.7, seed=23).border, by=flow, amount=0.16)
thin = warp(worley(scale=17, bend=0.7, seed=24).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=25).smoothstep(0.32, 0.6)
stone = palette(colors=[(0.0, "#1f3a30"), (0.33, "#2c4f41"), (0.67, "#3d6553"), (1.0, "#172c25")], size=0.22, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#a9c7b4", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
