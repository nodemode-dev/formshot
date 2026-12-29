# Damascus steel, 20 cm across: folded layers etched dark and bright, in rose and raindrop figure, polished between
layers_ = 11       # number of folds (4 to 24)
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=2) - 0.5)
hill = warp(fbm(freq=3, octaves=2, gain=0.4, seed=3), by=flow, amount=0.2)
drop = scatter(count=40, size=0.07, scale=(0.5, 1), softness=1, evenness=0.8, combine="max", seed=4)
f    = hill + 0.16 * drop.height
line = 0.5 + 0.5 * sin(f * 6.2832 * layers_)
wide = 0.5 + 0.5 * sin(f * 6.2832 * layers_ * 0.37)
band = (line + 0.35 * wide - 0.2).smoothstep(0.35, 0.65)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=5)
col  = mix("#7d7f82", "#e2e3e2", band) * (0.92 + 0.14 * fine)
material(relief=0.0008, tile_size=0.2, base=surface(albedo=col, metallic=1, roughness=mix(0.48, 0.2, band) + 0.05 * fine, height=0.4 + 0.2 * band + 0.05 * fine))
