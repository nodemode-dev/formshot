# Satin, 50 cm across: long glossy floats, slow diagonal folds, soft folds that catch the light
folds = 0.6        # depth of the folds
flow = vec2(fbm(freq=3, octaves=1, seed=49) - 0.5, fbm(freq=3, octaves=1, seed=50) - 0.5)
wave = warp(waves(shape="sine", freq=(2, 2)), by=flow, amount=0.12)
wide = warp(waves(shape="sine", freq=(2, -1)), by=flow, amount=0.3)
fold = 0.65 * wave.smoothstep(0, 1) + 0.35 * wide
thr  = aniso_noise(scale=(24, 480), octaves=3, gain=0.8, seed=52)
nap  = fbm(freq=128, octaves=3, gain=0.9, seed=53)
col  = mix("#b87f73", "#d3a094", (0.6 * fold + 0.4 * thr).clamp())
material(relief=0.045, tile_size=0.5, base=surface(albedo=col, roughness=0.26 + 0.14 * thr + 0.06 * nap, height=folds * fold + 0.012 * thr))
