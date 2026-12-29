# Cotton velvet, 40 cm across: dense pile crushed into creases, brushed in broad strokes that turn light and dark
strokes = 0.5      # contrast of the brush strokes
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=42) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=43) - 0.5)
lie  = warp(fbm(freq=7, octaves=6, gain=0.58, mode="ridged", seed=44), by=flow, amount=0.2)
nap  = fbm(freq=128, octaves=4, gain=1.0, seed=45)
pile = aniso_noise(scale=(180, 90), octaves=3, gain=0.8, seed=46)
side = (0.5 + (lie - 0.5) * 3 * strokes).clamp()
col  = mix("#0f3a2c", "#2f7a60", 0.65 * side + 0.35 * pile) * (0.7 + 0.5 * nap)
material(relief=0.004, tile_size=0.4, base=surface(albedo=col, roughness=0.82 - 0.22 * side, height=0.5 * lie + 0.25 * pile + 0.15 * nap))
