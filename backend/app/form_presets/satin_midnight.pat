# Satin, 50 cm across: long glossy floats, crumpled into small sharp folds, soft folds that catch the light
folds = 0.6        # depth of the folds
flow = vec2(fbm(freq=3, octaves=1, seed=47) - 0.5, fbm(freq=3, octaves=1, seed=48) - 0.5)
wave = warp(fbm(freq=4, octaves=3, gain=0.45, mode="ridged", seed=57), by=flow, amount=0.2)
wide = warp(waves(shape="sine", freq=(2, -1)), by=flow, amount=0.3)
fold = 0.65 * wave.smoothstep(0, 1) + 0.35 * wide
thr  = aniso_noise(scale=(24, 480), octaves=3, gain=0.8, seed=50)
nap  = fbm(freq=128, octaves=3, gain=0.9, seed=51)
col  = mix("#1b2240", "#2a345c", (0.6 * fold + 0.4 * thr).clamp())
material(relief=0.045, tile_size=0.5, base=surface(albedo=col, roughness=0.26 + 0.14 * thr + 0.06 * nap, height=folds * fold + 0.012 * thr))
