# Black ice on asphalt, 1.5 m across: glassy invisible film frozen over road stone, dry patches, trapped air and a rim of white frost
ice_ = 0.55        # how much of the road is iced
k    = aggregate(size=0.0075, smallest=0.002, proud=0.8, seed=131)
q    = tile_random(k.id, seed=132).value
soft = fbm(freq=3, octaves=7, gain=0.62, seed=133)
g    = soft + 0.05 * k.height
film = (g - 0.68 + 0.36 * ice_).smoothstep(0, 0.03)
rim  = (0.045 - abs(g - 0.67 + 0.36 * ice_)).smoothstep(0, 0.045)
fro  = fbm(freq=80, octaves=5, gain=0.95, seed=134)
frost = (rim * 0.8 + fro - 0.75).smoothstep(0, 0.2)
air  = colonies(density=film, size=0.035, levels=3, amount=0.3, texture="smooth", edge=0.3, seed=135)
crk  = fractures(mode="network", scale=6, width=0.0015, wiggle=0.35, branches=0.6, seed=136).depth * film
st   = mix("#3a3b3d", ramp(q, ["#55575a", "#6b6862", "#47494d", "#7b7771"]), k.height.smoothstep(0.2, 0.6))
col  = mix(st, st * 0.62, film)
col  = mix(mix(col, "#93a3aa", max(air.rim * 0.6, air.mask * 0.2) * film), "#d5dfe3", max(frost * 0.85, crk * 0.6))
road = 0.55 * k.height
material(relief=0.012, tile_size=1.5, base=surface(albedo=col, roughness=mix(mix(0.85, 0.05, film), 0.8, frost), height=mix(road, 0.55 + 0.12 * soft + 0.03 * k.height, film) + 0.06 * frost))
