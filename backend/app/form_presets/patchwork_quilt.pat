# Patchwork quilt, 1.2 m across: cotton squares of stripes, dots and plains, hand-quilted in diagonal lines over soft wadding
loft = 0.6         # puffiness between the stitch lines
t    = tiles(count=(6, 6), gap=0.0015, bevel=0.012, seed=1)
r, s, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
pick1 = ramp(r, [(0, "#b9483f"), (0.17, "#e6dcc4"), (0.34, "#3f5d7d"), (0.5, "#d9a441"), (0.66, "#7a8f62"), (0.83, "#c98b86")], interpolation="constant")
pick2 = ramp(s, [(0, "#efe7d6"), (0.4, "#2f3d55"), (0.6, "#a83e36"), (0.8, "#d8c69a")], interpolation="constant")
stripe = waves(shape="square", freq=(60, 0)).blur(0.0006)
dots = repeat(repeat(shape(shape="disc", size=(0.45, 0.45), softness=0.1).mask, count=12), count=4)
kind = q
mark = stripe * (0.33 - kind).smoothstep(0, 0.001) + dots * (kind - 0.33).smoothstep(0, 0.001) * (0.66 - kind).smoothstep(0, 0.001)
d1   = abs(waves(shape="triangle", freq=(6, 6)) - 0.0)
d2   = abs(waves(shape="triangle", freq=(6, -6)) - 0.0)
puff = min(d1, d2).clamp().pow(0.4)
line = min(d1, d2).smoothstep(0.05, 0.015)
dash = line * waves(shape="square", freq=(64, 0)).blur(0.0008)
yarn = fbm(freq=128, octaves=4, gain=1.0, seed=5)
soft = fbm(freq=14, octaves=5, gain=0.6, seed=6)
cloth = mix(pick1, pick2, mark * 0.85) * (0.7 + 0.5 * yarn + 0.1 * soft)
material(relief=0.018, tile_size=1.2, base=surface(albedo=mix(cloth * (1 - 0.3 * t.edge.smoothstep(0.6, 1)), "#f2ecdf", dash * 0.8), roughness=0.88, height=loft * puff + 0.12 * t.height + 0.1 * soft + 0.015 * yarn))
