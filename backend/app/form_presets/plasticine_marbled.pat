# Marbled plasticine, 12 cm across: two-colour clay kneaded and twisted into long folds, blue and white with pink threads, thumb-pressed
knead = 0.6        # how often it was folded
flow = vec2(fbm(freq=2, octaves=3, gain=0.42, seed=761) - 0.5, fbm(freq=2, octaves=3, gain=0.42, seed=762) - 0.5)
f    = warp(waves(shape="sine", freq=(2, 3)), by=flow, amount=0.25 + 0.24 * knead)
g    = warp(waves(shape="triangle", freq=(5, 7)), by=flow, amount=0.25 + 0.24 * knead)
fine = fbm(freq=24, octaves=6, gain=0.66, seed=763)
v    = 0.65 * f + 0.35 * g
col  = ramp(v + 0.04 * (fine - 0.5), [(0, "#2f5fae"), (0.3, "#3f78c4"), (0.34, "#eae4da"), (0.5, "#efeae0"), (0.53, "#e07a94"), (0.57, "#efeae0"), (0.66, "#8fb4dc"), (0.7, "#3468b6")])
dent = scatter(count=36, size=0.09, scale=(0.5, 1), softness=1, rough=0.2, seed=764)
rid  = warp(waves(shape="sine", freq=(40, 28)), amount=0.03, freq=3, seed=765) * dent.height.smoothstep(0.25, 0.5)
material(relief=0.04, tile_size=0.12, base=surface(albedo=col * (0.93 + 0.12 * fine), roughness=0.42 + 0.14 * fine - 0.08 * rid, height=0.5 + 0.2 * g + 0.2 * f - 0.25 * dent.height + 0.03 * rid + 0.05 * fine))
