# Potion, 20 cm across: magenta brew in slow swirls with floating gold dust, chains of clear bubbles, a paler froth at the rims
fizz = 0.5         # number of bubbles
flow = vec2(fbm(freq=2, octaves=4, gain=0.45, seed=981) - 0.5, fbm(freq=2, octaves=4, gain=0.45, seed=982) - 0.5)
f    = warp(fbm(freq=3, octaves=5, gain=0.5, seed=983), by=flow, amount=0.4)
g    = warp(aniso_noise(scale=(24, 6), octaves=4, gain=0.6, seed=984), by=flow, amount=0.45)
b1   = scatter(density=g.smoothstep(0.3, 0.7), count=int(20 + 160 * fizz), size=0.05, scale=(0.2, 1), softness=1, evenness=0.4, outline="clean", seed=985)
b2   = scatter(density=f.smoothstep(0.35, 0.6), count=int(200 + 1800 * fizz), size=0.011, scale=(0.3, 1), softness=1, outline="clean", seed=986)
hb   = max(b1.height, 0.3 * b2.height)
rim  = max((0.1 - abs(b1.height - 0.12)).smoothstep(0, 0.08), 0.8 * (0.2 - abs(b2.height - 0.25)).smoothstep(0, 0.15))
dot_ = scatter(count=1500, size=0.0028, scale=(0.3, 1), profile="flat", density=g, seed=987).height
hi   = scatter(count=1, size=0.001, seed=988).height
v    = 0.55 * f + 0.5 * g
col  = ramp(v, [(0.25, "#4a1058"), (0.42, "#8f1f86"), (0.55, "#cf3f9a"), (0.7, "#f07ab0"), (0.85, "#f5bcc8")])
col  = mix(mix(col, "#f2d0de", rim * 0.6), "#f0cf7a", dot_.smoothstep(0.3, 0.6) + 0 * hi)
material(relief=0.03, tile_size=0.2, base=surface(albedo=col, roughness=0.05 + 0.08 * f + 0.25 * dot_, height=0.4 + 0.12 * v + 0.42 * hb.pow(0.6), emissive=mix("#c020a0", "#ff9ad0", v.clamp()) * v.smoothstep(0.4, 0.9) * 0.9))
