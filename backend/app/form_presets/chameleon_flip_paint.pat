# Chameleon flip paint, 40 cm across: colour-shift lacquer sliding from teal through violet to copper in slow folds, pearl dust, orange peel
shift = 0.5        # where the colour stands
fold_ = warp(fbm(freq=2, octaves=2, gain=0.35, seed=686), amount=0.12, freq=2, octaves=2, seed=693).auto_levels()
f    = worley(scale=210, seed=700)
r    = tile_random(f.id, seed=707).value
peel = fbm(freq=36, octaves=2, gain=0.4, seed=714)
v    = (0.75 * fold_ + 0.1 * r + 0.5 * (shift - 0.5) + 0.08).clamp()
col  = ramp(v, [(0, "#4fb39a"), (0.2, "#4f9ec4"), (0.4, "#7a83d8"), (0.58, "#a873cc"), (0.75, "#cf7a9c"), (0.9, "#dd9a6a"), (1, "#d9bd72")])
spark = (r - 0.94).smoothstep(0, 0.06)
material(relief=0.012, tile_size=0.4, base=surface(albedo=mix(col, "#eef0ee", 0.5 * spark), metallic=1, roughness=0.13 + 0.08 * r, height=0.75 * fold_ + 0.012 * peel))
