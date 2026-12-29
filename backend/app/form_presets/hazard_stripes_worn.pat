# Hazard stripes, 1 m across: black and yellow floor paint dragged by pallets, bare concrete in the scrapes
wear = 0.45        # how much paint has gone
band = waves(shape="square", freq=(4, 4)).blur(0.0008)
ground = fbm(freq=6, octaves=9, gain=0.7, seed=1)
drag = scratches(count=int(70 + 200 * wear), bundle_size=5, bundle_width=0.02, length=(0.1, 0.5), width=0.003, angle_spread=30, breakup=0.5, seed=2)
d    = fine_detail(size=0.02, specks=0.45, pits=0.35, seed=3)
k    = peel_off(density=ground, amount=0.05 + 0.45 * wear, size=0.03, rough=0.8, seed=4)
gone = max(k.gone, (drag + 0.4 * ground - 0.72).smoothstep(0, 0.08))
grey = palette(colors=[(0, "#8a867e"), (0.5, "#9d9991"), (1, "#75716a")], size=0.07, seed=5) * (0.5 + d.tone)
paint = mix(mix("#d9a21c", "#eebc3c", d.tone), mix("#232324", "#3a3a3a", d.tone), band)
grime = ground.smoothstep(0.45, 0.7) * 0.35
material(relief=0.002, tile_size=1.0, base=surface(albedo=mix(mix(paint, "#5d5548", grime), grey, gone), roughness=mix(0.5 + 0.12 * d.tone + 0.3 * grime, 0.9, gone), height=0.5 + 0.12 * (1 - gone) + 0.1 * k.edge + 0.14 * d.height))
