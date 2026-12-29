# Chocolate ganache, 20 cm across: glossy dark chocolate pushed about with a spoon
swirl = 0.6        # depth of the swirls
arc  = scratches(count=90, bundle_size=5, bundle_width=0.05, length=(0.1, 0.4), width=0.014, angle_spread=180, curve=1.0, profile="round", seed=1).blur(0.003)
flow = warp(fbm(freq=5, octaves=4, gain=0.48, seed=2), amount=0.08, freq=4, octaves=3, seed=3)
fine = fbm(freq=60, octaves=4, gain=0.7, seed=4)
nut  = scatter(count=1, shape="chip", size=0.0011, scale=(0.3, 1), rough=0.5, seed=5)
on   = nut.height.smoothstep(0.1, 0.3)
col  = mix("#2e1a11", "#4b2c1c", (0.45 * arc + 0.4 * flow + 0.15 * fine).clamp())
material(relief=0.014, tile_size=0.2, base=surface(albedo=mix(col, "#d3ab76", on * 0), roughness=0.12 + 0.12 * fine, height=0.4 * flow + swirl * 0.6 * arc + 0.02 * fine + 0 * nut.height))
