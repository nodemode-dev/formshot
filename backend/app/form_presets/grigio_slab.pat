# Grey Carnico marble, 1.8 m across: deep grey with chalk threads, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=57)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=71) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=72) - 0.5)
line = warp(fbm(freq=7, octaves=7, gain=0.5, mode="ridged", seed=73), by=flow, amount=0.12).smoothstep(0.72, 1)
stone = palette(colors=[(0.0, "#4f5356"), (0.33, "#62676a"), (0.67, "#74797c"), (1.0, "#43474a")], size=0.22, speckle=0.3, seed=59) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#cfd2d2", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
