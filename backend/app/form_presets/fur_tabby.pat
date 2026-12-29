# Short fur, 25 cm across: grey tabby stripes, hairs lying one way with pale tips and dark roots
stripes = 0.6      # strength of the stripes
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=1) - 0.5, 0.4 * (fbm(freq=3, octaves=3, gain=0.5, seed=2) - 0.5))
hair = warp(aniso_noise(scale=(256, 14), octaves=3, gain=0.75, seed=3), by=flow, amount=0.1)
tuft = warp(aniso_noise(scale=(44, 9), octaves=3, gain=0.6, seed=4), by=flow, amount=0.1)
bar  = warp(waves(shape="sine", freq=(1, 7)), amount=0.05, freq=4, octaves=4, seed=5) + 0.35 * (hair - 0.5)
dark = bar.smoothstep(0.55, 0.72) * stripes
grey = mix("#5d564e", "#c9bda9", 0.5 * hair + 0.45 * tuft)
black = mix("#1f1b18", "#5b5148", 0.6 * hair + 0.3 * tuft)
tick = scratches(count=2600, length=(0.02, 0.06), width=0.001, angle=92, angle_spread=24, curve=0.3, seed=6)
material(relief=0.016, tile_size=0.25, base=surface(albedo=mix(mix(grey, black, dark), "#eee5d6", tick * 0.35), roughness=0.72 + 0.12 * tuft, height=0.45 * hair + 0.4 * tuft + 0.15 * tick))
