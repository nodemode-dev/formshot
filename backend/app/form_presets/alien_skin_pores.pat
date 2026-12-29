# Alien skin, 30 cm across: blue grey hide of soft swellings with ringed pores, dark freckles gathering in bands, a pearly violet sheen
spots = 0.5        # number of freckles
c    = worley(scale=16, jitter=0.9, bend=0.1, seed=1361)
b    = worley(scale=60, jitter=1, bend=0.2, seed=1362)
z    = fbm(freq=3, octaves=4, gain=0.5, seed=1363)
band = warp(waves(shape="sine", freq=(2, 3)), amount=0.12, freq=3, octaves=3, seed=1364)
r    = tile_random(c.id, seed=1365).value
sw   = (1 - c.f1.smoothstep(0, 0.75)).pow(0.7)
p    = scatter(density=band.smoothstep(0.2, 0.7), count=170, size=0.026, scale=(0.35, 1), softness=1, evenness=0.8, rough=0.15, seed=1366)
pit  = p.height.smoothstep(0.45, 0.75)
ringp = (0.22 - abs(p.height - 0.33)).smoothstep(0, 0.2)
fk   = scatter(density=band, count=int(300 + 3000 * spots), size=0.007, scale=(0.2, 1), rough=0.6, seed=1367).height.smoothstep(0.1, 0.3)
fine = b.border.smoothstep(0, 0.3)
base_ = ramp((0.55 * band + 0.3 * r + 0.3 * (z - 0.5) + 0.1), [(0, "#a9b4b4"), (0.35, "#7f98a4"), (0.65, "#557488"), (1, "#3c4f70")])
base_ = mix(base_, "#a08ab8", (sw - 0.5).smoothstep(0, 0.4) * 0.35)
col  = mix(mix(base_, "#2c3448", fk * 0.7), "#c49aa4", ringp * 0.55)
material(relief=0.035, tile_size=0.3, base=surface(albedo=mix(col, "#3a2434", pit) * (0.9 + 0.14 * fine), roughness=0.34 + 0.16 * (1 - fine) - 0.08 * sw, height=0.4 + 0.3 * sw + 0.2 * z + 0.12 * ringp - 0.3 * pit + 0.05 * fine))
