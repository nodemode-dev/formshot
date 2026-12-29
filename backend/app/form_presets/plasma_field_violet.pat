# Plasma screen, 1 m across: violet lightning crawling over dark glass
power = 0.6        # brightness
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=2) - 0.5)
a    = warp(fbm(freq=4, octaves=7, gain=0.52, mode="ridged", seed=3), by=flow, amount=0.25)
b    = warp(fbm(freq=8, octaves=6, gain=0.52, mode="ridged", seed=4), by=flow, amount=0.2)
bolt = max(a.smoothstep(0.84, 1), 0.5 * b.smoothstep(0.85, 1))
halo = a.smoothstep(0.55, 1).pow(2) * 0.25
material(relief=0.004, tile_size=1, base=surface(albedo=mix("#221c34", "#3a2c5c", a), roughness=0.12 + 0.1 * b, height=0.5 + 0.2 * a, emissive=mix("#7a3cff", "#e9d8ff", bolt) * ((bolt + halo) * power * 1.8)))
