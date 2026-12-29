# Energy cells, 1 m across: hexagon cells lit from inside, amber behind dark frames
power = 0.6        # brightness
h    = hex(count=(8, 10), gap=0.007, bevel=0.012, height_var=0, seed=1)
r    = tile_random(h.id, seed=2).value
w    = fbm(freq=30, octaves=5, gain=0.6, seed=3)
core = h.height.smoothstep(0.4, 1)
frame = 1 - h.height.smoothstep(0.05, 0.25)
col  = mix("#7a4a14", "#2b2c30", frame)
material(relief=0.012, tile_size=1, base=surface(albedo=col, roughness=mix(0.15 + 0.1 * w, 0.4, frame), height=mix(0.35 + 0.1 * core, 0.9, frame), emissive=mix("#ff6a00", "#ffd27a", core * w) * (core * (0.25 + 0.75 * r) * (0.7 + 0.6 * w) * power * 1.6)))
