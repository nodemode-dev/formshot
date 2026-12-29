# Toon bricks, 1.6 m across: chunky rounded blocks in warm reds, painted highlights along the tops, a few cracked
bright = 0.6       # strength of the painted highlights
t    = tiles(count=(4, 9), row_offset=0.5, gap=0.014, bevel=0.022, height_var=0.35, row_jitter=0.08, size_var=0.12, corner=0.012, wear=0.25, seed=1)
r    = tile_random(t.id, seed=2).value
face = t.height.smoothstep(0.05, 0.2)
brush = warp(fbm(freq=9, octaves=3, gain=0.45, seed=3), amount=0.03, freq=8, seed=4)
crk  = crack_line(count=(4, 9), start=(0.35, 0.1), end=(0.6, 0.9), chance=0.18, width=0.005, wiggle=0.5, branches=1, rough=0.1, seed=5).depth
col  = ramp(r, [(0, "#b9543c"), (0.3, "#cc6a48"), (0.55, "#a8483a"), (0.8, "#d8845c")], interpolation="constant")
col  = mix(col * 0.85, col * 1.12, brush.smoothstep(0.46, 0.54))
top  = (1 - t.uv.y).smoothstep(0.82, 0.88) * face * brush.smoothstep(0.38, 0.45)
low  = t.uv.y.smoothstep(0.78, 0.84) * face
col  = mix(mix(col, "#f2b48a", top * bright), "#7a3230", low * 0.4)
material(relief=0.035, tile_size=1.6, base=surface(albedo=mix("#6b5a5c", mix(col, "#5a2a28", crk.smoothstep(0.2, 0.5)), face), roughness=0.85, height=0.85 * t.height - 0.12 * crk * face + 0.05 * brush))
