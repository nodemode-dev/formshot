# Buttercream, 20 cm across: pale yellow cream combed in long waves
swirl = 0.6        # depth of the swirls
arc  = warp(waves(shape="sine", freq=(0, 14)), by=vec2(0, waves(shape="sine", freq=(3, 0)) - 0.5), amount=0.09)
flow = warp(fbm(freq=5, octaves=4, gain=0.48, seed=25), amount=0.08, freq=4, octaves=3, seed=26)
fine = fbm(freq=60, octaves=4, gain=0.7, seed=27)
nut  = scatter(count=1, shape="chip", size=0.0011, scale=(0.3, 1), rough=0.5, seed=28)
on   = nut.height.smoothstep(0.1, 0.3)
col  = mix("#e3d2a3", "#f0e4c2", (0.45 * arc + 0.4 * flow + 0.15 * fine).clamp())
material(relief=0.014, tile_size=0.2, base=surface(albedo=mix(col, "#d3ab76", on * 0), roughness=0.42 + 0.12 * fine, height=0.4 * flow + swirl * 0.6 * arc + 0.02 * fine + 0 * nut.height))
