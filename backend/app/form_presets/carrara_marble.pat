# Carrara marble slab, 1.5 m across: soft white, feathered grey veins that split and drift one way, a honed sheen
veins = 0.6        # strength of the grey veins
flow = vec2(fbm(freq=3, octaves=6, gain=0.55, seed=1) - 0.5, fbm(freq=3, octaves=6, gain=0.55, seed=2) - 0.5)
band = warp(waves(shape="sine", freq=(2, 3)), by=flow, amount=0.4)
fine = warp(fbm(freq=4, octaves=9, gain=0.58, mode="ridged", seed=3), by=flow, amount=0.25)
wisp = fine.smoothstep(0.62, 0.98) * band.smoothstep(0.25, 0.8)
haze = band.smoothstep(0.35, 1) * fbm(freq=6, octaves=8, gain=0.65, seed=4).smoothstep(0.3, 0.75)
d    = fine_detail(size=0.01, specks=0.3, pits=0.05, cracks=0.03, seed=5)
white = mix("#dcdad6", "#f1efea", d.tone)
stone = mix(mix(white, "#b3b6b8", haze * veins), "#747a80", wisp * veins)
material(relief=0.0006, tile_size=1.5, base=surface(albedo=stone, roughness=0.2 + 0.1 * d.tone + 0.08 * wisp, height=0.5 + 0.12 * d.height - 0.1 * wisp))
