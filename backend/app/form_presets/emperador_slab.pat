# Emperador marble, 1.8 m across: coffee brown broken into large pieces and healed with broad cream seams, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
net  = warp(worley(scale=2, bend=0.9, seed=123).border, by=flow, amount=0.16)
thin = warp(worley(scale=5, bend=0.8, seed=124).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=25).smoothstep(0.32, 0.6)
stone = palette(colors=[(0.0, "#3f2a20"), (0.33, "#5b3d2d"), (0.67, "#775340"), (1.0, "#8d6a53")], size=0.22, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
line = max(line, (0.08 - net).smoothstep(0, 0.07))
stone = mix(stone, "#d9c3a3", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
