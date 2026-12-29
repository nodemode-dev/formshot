# Chocolate bar, 15 cm across: moulded pillow squares, tempered shine, bloom at the corners, snapped crumbs
bloom = 0.35       # pale fat bloom
t    = tiles(count=(4, 6), gap=0.004, bevel=0.022, seed=1)
r    = tile_random(t.id, seed=2).value
inn  = min(min(t.uv.x, 1 - t.uv.x) * 1.5, min(t.uv.y, 1 - t.uv.y))
line = (0.02 - abs(inn - 0.24)).smoothstep(0, 0.02)
soft = fbm(freq=5, octaves=8, gain=0.65, seed=3)
wave = fbm(freq=9, octaves=3, gain=0.4, seed=4)
cr   = scatter(count=80, shape="chip", size=0.008, scale=(0.2, 1), seed=5)
pale = (soft - 0.72 + 0.35 * bloom).smoothstep(0, 0.14)
col  = mix("#3a2015", "#57331f", 0.4 * soft + 0.3 * r + 0.3 * wave)
col  = mix(mix(col, "#a58670", pale * 0.5), "#6b4128", cr.height * 0.6)
material(relief=0.03, tile_size=0.15, base=surface(albedo=col, roughness=0.2 + 0.1 * wave + 0.3 * pale + 0.2 * cr.height, height=0.85 * t.height - 0.06 * line + 0.05 * wave + 0.08 * cr.height))
