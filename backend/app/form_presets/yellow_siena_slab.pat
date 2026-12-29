# Siena yellow marble, 1.8 m across: egg-yolk yellow with violet-brown threads, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=67)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=81) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=82) - 0.5)
net  = warp(worley(scale=4, bend=0.7, seed=83).border, by=flow, amount=0.3)
thin = warp(worley(scale=11, bend=0.7, seed=84).border, by=flow, amount=0.12)
line = max((0.045 - net).smoothstep(0, 0.045), 0.55 * (0.05 - thin).smoothstep(0, 0.05)) * fbm(freq=5, octaves=6, gain=0.6, seed=85).smoothstep(0.32, 0.6)
stone = palette(colors=[(0.0, "#c98f2f"), (0.33, "#d9a548"), (0.67, "#e6bd6c"), (1.0, "#b67a20")], size=0.22, speckle=0.3, seed=69) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#6d4a3a", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
