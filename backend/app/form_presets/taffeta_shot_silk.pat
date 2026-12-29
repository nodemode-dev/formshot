# Shot taffeta, 50 cm across: crisp silk that turns from copper to violet, sharp paper-like folds, warp and weft of different colours
change = 0.7       # how far the colour turns
f    = folded(count=(4, 4), fold=0.0, rumple=0.75, crumple=0.65, stiff=0.85, uneven=0.7, seed=598)
sl   = f.height - warp(f.height, by=vec2(1.0, 0.35), amount=0.012)
turn = (0.5 + sl * 9 * change).clamp()
thr  = aniso_noise(scale=(24, 480), octaves=3, gain=0.8, seed=415)
rib  = waves(shape="sine", freq=(0, 64))
fine = fbm(freq=128, octaves=3, gain=0.9, seed=613)
body = ramp(turn, [(0, "#4b2a6b"), (0.35, "#8a3f6e"), (0.6, "#c0633f"), (1, "#eda968")]) * (0.8 + 0.25 * thr + 0.1 * rib)
material(relief=0.045, tile_size=0.5, base=surface(albedo=body, roughness=0.3 + 0.14 * thr + 0.06 * fine, height=f.height + 0.008 * thr + 0.006 * rib))
