# Peanut butter, 20 cm across: smooth tan paste with a few fat knife strokes and chopped nuts
swirl = 0.6        # depth of the swirls
arc  = scratches(count=26, bundle_size=2, bundle_width=0.06, length=(0.2, 0.5), width=0.034, angle_spread=180, curve=1.0, profile="round", seed=25).blur(0.003)
flow = warp(fbm(freq=5, octaves=4, gain=0.48, seed=26), amount=0.08, freq=4, octaves=3, seed=27)
fine = fbm(freq=60, octaves=4, gain=0.7, seed=28)
nut  = scatter(count=420, shape="chip", size=0.014, scale=(0.3, 1), rough=0.5, seed=29)
on   = nut.height.smoothstep(0.1, 0.3)
col  = mix("#a8733a", "#c9965a", (0.45 * arc + 0.4 * flow + 0.15 * fine).clamp())
material(relief=0.014, tile_size=0.2, base=surface(albedo=mix(col, "#d3ab76", on * 0.8), roughness=0.42 + 0.12 * fine, height=0.4 * flow + swirl * 0.6 * arc + 0.02 * fine + 0.25 * nut.height))
