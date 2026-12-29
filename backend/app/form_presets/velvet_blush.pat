# Cotton velvet, 40 cm across: dense pile falling in soft upright folds, brushed in broad strokes that turn light and dark
strokes = 0.5      # contrast of the brush strokes
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=44) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=45) - 0.5)
lie  = warp(waves(shape="sine", freq=(5, 0)), by=flow, amount=0.12)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=47)
pile = aniso_noise(scale=(180, 90), octaves=3, gain=0.8, seed=48)
side = (0.5 + (lie - 0.5) * 3 * strokes).clamp()
col  = mix("#8a5850", "#dcaea4", 0.65 * side + 0.35 * pile) * (0.7 + 0.5 * nap)
material(relief=0.02, tile_size=0.4, base=surface(albedo=col, roughness=0.82 - 0.22 * side, height=0.5 * lie + 0.25 * pile + 0.15 * nap))
