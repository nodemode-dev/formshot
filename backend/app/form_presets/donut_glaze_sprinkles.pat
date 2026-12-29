# Pink icing with sprinkles, 12 cm across: thick glossy glaze, sugar rods in seven colours lying every way
many = 0.6         # how many sprinkles
s    = scatter(count=int(150 + 450 * many), shape="line", size=0.022, scale=(0.8, 1), aspect=0.2, angle_spread=360, evenness=0.75, value=(0.7, 1), profile="dome", softness=1, seed=1)
r    = tile_random(s.id, seed=2).value
hue  = ramp(r, [(0, "#f5f0e4"), (0.15, "#e8443f"), (0.3, "#f7c62f"), (0.45, "#3f9fd8"), (0.6, "#6cbf4b"), (0.74, "#f08a2c"), (0.87, "#8a55b8")], interpolation="constant")
flow = fbm(freq=4, octaves=3, gain=0.4, seed=3)
on   = s.height.smoothstep(0.1, 0.25)
near = on.blur(0.006) * (1 - on)
ice  = mix("#e58aa8", "#f6b7c9", 0.6 * flow + 0.3)
fine = fbm(freq=80, octaves=3, gain=0.8, seed=4)
material(relief=0.024, tile_size=0.12, base=surface(albedo=mix(ice * (1 - 0.2 * near), hue * (0.88 + 0.2 * fine), on), roughness=mix(0.1 + 0.06 * flow, 0.32 + 0.1 * fine, on), height=0.45 * flow + 0.5 * s.height.pow(0.6) + 0.08 * near))
