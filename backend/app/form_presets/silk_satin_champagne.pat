# Champagne silk satin, 60 cm across: heavy liquid folds, close floats that turn the light, a thread pulled here and there
drape = 0.6        # depth of the folds
flow = vec2(fbm(freq=2, octaves=1, seed=1) - 0.5, fbm(freq=2, octaves=1, seed=2) - 0.5)
fold = warp(waves(shape="sine", freq=(4, 1)), by=flow, amount=0.11)
side = warp(waves(shape="sine", freq=(9, -1)), by=flow, amount=0.09)
hang = (0.68 * fold + 0.32 * side).pow(1.4)
yarn = aniso_noise(scale=(480, 24), octaves=2, gain=0.6, seed=3)
snag = scratches(count=26, length=(0.05, 0.3), width=0.0007, angle=90, angle_spread=2, seed=4)
col  = mix("#b89a78", "#e8d3b5", 0.35 + 0.45 * hang + 0.25 * yarn)
material(relief=0.045, tile_size=0.6, base=surface(albedo=col, roughness=0.27 + 0.1 * yarn + 0.1 * snag, height=drape * hang + 0.004 * yarn + 0.004 * snag))
