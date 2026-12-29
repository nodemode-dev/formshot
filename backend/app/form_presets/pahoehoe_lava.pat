# Ropy lava, 2 m across: cooled skin dragged into bunched cords, glassy black with bronze and blue bloom, cracks across the folds
bloom = 0.4        # metallic bloom on the glass
flow = vec2(fbm(freq=2, octaves=4, gain=0.5, seed=1) - 0.5, fbm(freq=2, octaves=4, gain=0.5, seed=2) - 0.5)
rope = warp(waves(shape="sine", freq=(1, 9)), by=flow, amount=0.5)
cord = warp(waves(shape="sine", freq=(2, 25)), by=flow, amount=0.42)
slow = fbm(freq=3, octaves=4, gain=0.5, seed=3)
skin = warp(aniso_noise(scale=(90, 20), octaves=4, gain=0.7, seed=4), by=flow, amount=0.3)
crk  = fractures(mode="network", scale=5, width=0.007, width_var=0.8, wiggle=0.6, branches=0.7, seed=5).depth
d    = fine_detail(size=0.02, specks=0.3, pits=0.4, seed=6)
h    = 0.5 * rope.pow(0.7) + 0.28 * cord * rope + 0.3 * slow
tint = ramp(fbm(freq=5, octaves=6, gain=0.62, seed=7), [(0.3, "#38424d"), (0.5, "#3c3835"), (0.7, "#6b5038")])
black = mix(mix("#242324", "#403d3c", d.tone), tint, bloom * (0.4 + 0.6 * skin))
material(relief=0.055, tile_size=2.0, base=surface(albedo=mix(black, "#1c1919", crk.smoothstep(0.2, 0.6)), roughness=0.4 + 0.25 * d.tone - 0.12 * skin, height=h + 0.03 * skin - 0.3 * crk + 0.03 * d.height))
