# Raku tiles, 50 cm across: copper lustre that turned blue and violet in the smoke, black crackle, matt burnt patches
smoke = 0.5        # how much of the glaze burnt black
t    = tiles(count=(3, 3), gap=0.008, bevel=0.012, height_var=0.15, size_var=0.08, wear=0.6, seed=1)
flow = warp(fbm(freq=3, octaves=8, gain=0.6, seed=2), amount=0.07, freq=5, octaves=4, seed=3)
burn = fbm(freq=5, octaves=9, gain=0.68, seed=4).smoothstep(0.72 - 0.3 * smoke, 0.8 - 0.25 * smoke)
net  = fractures(mode="network", scale=16, width=0.003, wiggle=0.4, branches=0.4, seed=5).depth
face = t.height.smoothstep(0.05, 0.3)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.4, seed=6)
lustre = ramp(flow, [(0.25, "#b8663a"), (0.4, "#d9925c"), (0.5, "#c08496"), (0.58, "#8593c4"), (0.68, "#6bb8b0"), (0.8, "#cf8a4a")])
coal  = max(burn, net.smoothstep(0.1, 0.3)).threshold(0.4)
glaze = mix(lustre * (0.95 + 0.25 * d.tone), "#2a2423" , coal)
metal = face.threshold(0.9) * (1 - coal)
material(relief=0.009, tile_size=0.5, base=surface(albedo=mix(mix("#26221f", "#403a35", d.tint), glaze, face), metallic=metal,
    roughness=mix(0.93, 0.2 + 0.2 * d.tone + 0.45 * burn, face), height=0.85 * t.height + 0.06 * d.height - 0.05 * net + 0.05 * flow))
