# Blue quartzite, 1.8 m across: sea-blue in long wavering layers with rusty seams, polished
veins = 0.6        # strength of the veins
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=7)
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=21) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=22) - 0.5)
band = warp(waves(shape="triangle", freq=(0, 7)), by=flow, amount=0.2)
lay2 = warp(aniso_noise(scale=(2, 34), octaves=6, gain=0.62, seed=36), by=flow, amount=0.2)
line = max((1 - 11 * abs(band - 0.5)).clamp() * fbm(freq=6, octaves=7, gain=0.65, seed=23).smoothstep(0.28, 0.55), 0.6 * warp(fbm(freq=5, octaves=8, gain=0.55, mode="ridged", seed=24), by=flow, amount=0.2).smoothstep(0.82, 1))
stone = palette(colors=[(0.0, "#7f9aa6"), (0.33, "#9ab2bb"), (0.67, "#b9cbd0"), (1.0, "#5f7f8f")], size=0.22, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone * (0.65 + 0.7 * lay2), "#c78f5a", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
