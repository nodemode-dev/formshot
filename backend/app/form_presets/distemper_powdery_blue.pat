# Old distemper, 1.4 m across: chalky blue wash brushed over older pink and green coats, powdering, rubbed through at shoulder height, brush crosses
rubbed = 0.45      # how much of the coats has gone
brush = 0.6        # strokes of the wide brush
s1   = aniso_noise(scale=(150, 9), octaves=4, gain=0.7, seed=1261)
s2   = aniso_noise(scale=(9, 150), octaves=4, gain=0.7, seed=1262)
way  = fbm(freq=5, octaves=3, seed=1263).smoothstep(0.42, 0.58)
st   = mix(s1, s2, way)
d    = fine_detail(size=0.03, specks=0.4, pits=0.25, cracks=0.2, seed=1264)
f    = fbm(freq=3, octaves=9, gain=0.68, seed=1265) + 0.16 * (st - 0.5)
a    = (f - 0.80 + 0.5 * rubbed).smoothstep(0, 0.035)
b    = (f - 0.87 + 0.5 * rubbed).smoothstep(0, 0.03)
c    = (f - 0.95 + 0.5 * rubbed).smoothstep(0, 0.03)
blue = mix("#6d8ea6", "#9db8c6", 0.25 + 0.75 * brush * st + 0.25 * (1 - brush))
wall = mix(mix(mix(blue, "#c9a59b", a), "#a9b59a", b), "#d2c8b4", c) * (0.6 + 0.8 * d.tone)
dust = fbm(freq=9, octaves=9, gain=0.75, seed=1266).smoothstep(0.45, 0.75)
wall = mix(wall, "#cdd3d2", 0.3 * dust)
material(relief=0.003, tile_size=1.4, base=surface(albedo=wall, roughness=0.97, height=0.5 + 0.35 * brush * st - 0.18 * a - 0.18 * b - 0.18 * c + 0.15 * d.height))
