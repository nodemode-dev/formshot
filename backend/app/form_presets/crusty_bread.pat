# Crusty loaf, 20 cm across: blistered golden crust split along the scores, pale crumb in the tears, flour dust
bake = 0.55        # how dark it was baked
soft = fbm(freq=5, octaves=8, gain=0.63, seed=1)
blis = scatter(count=700, size=0.01, scale=(0.2, 1), softness=1, evenness=0.3, seed=2)
slash = warp(waves(shape="triangle", freq=(1, 3)), amount=0.05, freq=4, octaves=6, seed=3)
tear = slash.smoothstep(0.84, 0.9)
lip  = (0.05 - abs(slash - 0.82)).smoothstep(0, 0.05)
crumb = fbm(freq=40, octaves=6, gain=0.75, seed=4)
crk  = fractures(mode="network", scale=14, width=0.0022, wiggle=0.6, branches=0.6, seed=5).depth
tone = 0.6 * soft + 0.3 * lip + 0.2 * blis.height + 0.55 * (bake - 0.5)
crust = ramp(tone, [(0.1, "#d99a4c"), (0.35, "#b96f2c"), (0.6, "#8d4a1b"), (0.9, "#54290f")])
inner = mix("#d9b577", "#f0dcb0", crumb)
flour = fbm(freq=9, octaves=8, gain=0.72, seed=6).smoothstep(0.52, 0.72) * (1 - tear) * 0.6
col  = mix(mix(mix(crust, "#5a2d12", crk.smoothstep(0.3, 0.7) * 0.4), inner, tear), "#f1e8d6", flour)
material(relief=0.045, tile_size=0.2, base=surface(albedo=col, roughness=0.6 + 0.25 * tear + 0.2 * flour, height=0.35 * soft + 0.3 * lip - 0.18 * tear + 0.12 * blis.height + 0.12 * crumb * tear - 0.06 * crk + 0.25))
