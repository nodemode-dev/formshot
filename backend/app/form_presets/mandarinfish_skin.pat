# Mandarinfish skin, 5 cm across: psychedelic winding bands, orange and moss green piped in electric blue
swirl = 0.5        # how strongly the bands wind
flow = vec2(fbm(freq=4, octaves=2, gain=0.4, seed=1701) - 0.5, fbm(freq=4, octaves=2, gain=0.4, seed=1702) - 0.5)
z    = warp(fbm(freq=4, octaves=2, gain=0.4, seed=1703), by=flow, amount=0.05 + 0.2 * swirl)
wave_ = 0.5 + 0.5 * sin(z * 6.2832 * 6)
zone = fbm(freq=5, octaves=2, gain=0.4, seed=1704)
fine = fbm(freq=100, octaves=5, gain=0.8, seed=1705)
org  = mix("#d9601c", "#f29a3a", fine)
moss = mix("#3f7a4a", "#86a84a", fine)
col  = mix(org, moss, (zone - 0.5).smoothstep(-0.02, 0.02))
edge = (0.16 - abs(wave_ - 0.45)).smoothstep(0, 0.05)
blue = mix("#1c4fc4", "#3fa0ea", wave_)
col  = mix(col, blue, wave_.smoothstep(0.62, 0.7))
col  = mix(col, "#1f2348", edge * 0.85)
dots = scatter(count=240, size=0.006, scale=(0.5, 1), softness=0.5, seed=1706).height
material(relief=0.006, tile_size=0.05, base=surface(albedo=mix(col, "#7fd0ee", dots * wave_.smoothstep(0.3, 0.1) * 0.8), roughness=0.16 + 0.14 * fine, height=0.4 * wave_ + 0.05 * fine))
