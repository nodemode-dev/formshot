# Patent leather, 30 cm across: mirror-red lacquer over fine creases that pull from one corner of wear
crease_ = 0.5      # depth of the wear creases
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=2) - 0.5)
fold = warp(1 - abs(2 * aniso_noise(scale=(3, 22), octaves=3, gain=0.5, seed=3) - 1), by=flow, amount=0.14)
zone = fbm(freq=2, octaves=3, gain=0.5, seed=4).smoothstep(0.35, 0.7)
soft = fbm(freq=4, octaves=3, gain=0.45, seed=5)
orange_ = fbm(freq=60, octaves=2, gain=0.5, seed=6)
line = fold.smoothstep(0.7, 1) * zone
dust = scatter(count=80, size=0.0012, scale=(0.4, 1), seed=7)
col  = mix("#8e0f16", "#b81d22", 0.5 * soft + 0.3 * orange_) * (1 - 0.25 * line)
material(relief=0.012, tile_size=0.3, base=surface(albedo=mix(col, "#c9a9a4", dust * 0.4), roughness=0.05 + 0.1 * line + 0.2 * dust, height=0.7 + 0.18 * soft - 0.3 * crease_ * line + 0.006 * orange_))
