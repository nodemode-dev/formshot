# Tortoiseshell acetate, 8 cm across: polished spectacle plastic, honey amber with dark brown clouds at different depths, soft edges
dark = 0.5         # share of dark patches
gloss = 0.5        # how glossy it is
soft = fbm(freq=6, octaves=6, gain=0.62, seed=702)
a    = warp(fbm(freq=5, octaves=3, gain=0.45, seed=711), amount=0.12, freq=4, octaves=3, seed=719)
b    = warp(fbm(freq=8, octaves=3, gain=0.5, seed=730), amount=0.1, freq=5, octaves=3, seed=737)
str_ = warp(aniso_noise(scale=(5, 24), octaves=3, gain=0.5, seed=746), amount=0.2, freq=3, octaves=3, seed=754)
top  = (a - 0.6 + 0.22 * dark).smoothstep(0, 0.05)
deep = (b - 0.6 + 0.26 * dark).smoothstep(0, 0.13)
amber = ramp(0.55 * str_ + 0.45 * soft, [(0.15, "#b9691c"), (0.5, "#dd9a3a"), (0.85, "#efc578")])
scr  = scratches(count=90, length=(0.03, 0.2), width=0.0006, angle_spread=180, curve=0.3, seed=765)
material(relief=0.0006, tile_size=0.08, base=surface(albedo=mix(mix(amber, "#7a3a12", deep * 0.75), mix("#2c1a12", "#452517", soft), top * 0.95),
    roughness=((0.06 + 0.05 * soft + 0.15 * scr) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 + 0.2 * soft - 0.2 * scr))
