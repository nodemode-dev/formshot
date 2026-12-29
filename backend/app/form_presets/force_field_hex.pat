# Energy shield, 1 m across: thin glowing hexagons, some cells charged, ripples of light passing from hits
power = 0.6        # brightness
h    = hex(count=(9, 10), gap=0.002, bevel=0.012, seed=1)
r    = tile_random(h.id, seed=2).value
line = h.edge.smoothstep(0.55, 0.95)
rip  = scatter(count=5, size=0.2, scale=(0.7, 1), softness=1, evenness=0.7, seed=3)
wave = (0.5 + 0.5 * sin(rip.height * 26)) * rip.height.smoothstep(0, 0.25)
cell = (r - 0.8).smoothstep(0, 0.2)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=4)
lit  = line * (0.35 + 1.4 * wave) + 0.2 * cell + 0.16 * wave * (1 - line)
col  = mix("#1d3550", "#7fd4ff", (0.55 * line + 0.25 * wave + 0.25 * cell).clamp())
material(relief=0.004, tile_size=1.0, base=surface(albedo=col, roughness=0.12 + 0.12 * soft, height=0.4 + 0.3 * h.height + 0.1 * wave, emissive=mix("#1f7bff", "#a6f0ff", (line * wave).clamp()) * lit * power * 4))
