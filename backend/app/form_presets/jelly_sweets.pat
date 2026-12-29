# Jelly sweets, 12 cm across: rounded cubes of clear colour heaped together, sugar-frosted on some faces
sugar = 0.4        # share of sugared sweets
w    = worley(scale=7, jitter=0.8, bend=0.1, seed=1)
r, q, s = tile_random(w.id, seed=2).value, tile_random(w.id, seed=3).value, tile_random(w.id, seed=4).value
dome = w.border.smoothstep(0.0, 0.38).pow(0.5)
hue  = ramp(r, [(0, "#d92532"), (0.2, "#f28a1c"), (0.4, "#f5cf2e"), (0.58, "#4fae3a"), (0.76, "#e8568c"), (0.9, "#6a45b0")], interpolation="constant")
soft = fbm(freq=6, octaves=4, gain=0.5, seed=5)
g    = worley(scale=170, seed=6)
gr   = tile_random(g.id, seed=7).value
on   = (sugar - s).smoothstep(0, 0.01) * (gr - 0.35).smoothstep(0, 0.05) * dome.smoothstep(0.3, 0.6)
body = mix(hue * 0.45, hue * 1.12, dome.smoothstep(0.1, 1))
material(relief=0.075, tile_size=0.12, base=surface(albedo=mix(body, "#f0ece6", on * 0.75), roughness=mix(0.07, 0.45, on), height=dome * (0.62 + 0.3 * q) + 0.04 * soft + 0.02 * on * gr, emissive=hue * dome * 0.12))
