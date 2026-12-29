# Hand-cut green zellige, 80 cm across: every square a little crooked, tilted and glazed in its own shade, bare clay where the edges chipped
crooked = 0.4      # how uneven the squares are laid
chips   = 0.35     # bare clay along the edges
t    = tiles(count=(8, 8), gap=0.003, bevel=0.007, height_var=0.3, size_var=0.25 * crooked, wear=0.6, seed=1)
a, b, c = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value, tile_random(t.id, seed=4).value
tilt = ((t.uv.x - 0.5) * (a - 0.5) + (t.uv.y - 0.5) * (b - 0.5)) * crooked
pool = fbm(freq=22, octaves=5, gain=0.55, seed=5)
face = t.height.smoothstep(0.02, 0.12)
bare = (t.edge + 0.7 * fbm(freq=60, octaves=5, gain=0.7, seed=6) - 1.45 + chips).smoothstep(0.0, 0.05) * face
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.3, seed=7)
glaze = ramp(0.65 * c + 0.35 * pool, [(0, "#0d3b2c"), (0.35, "#17604a"), (0.65, "#2b8262"), (1, "#7fb99a")]) * (0.75 + 0.5 * d.tone)
clay  = mix("#a8694a", "#c99a78", d.tone)
grout = mix("#8f887a", "#b9b2a3", fbm(freq=96, octaves=4, gain=0.8, seed=8))
material(relief=0.012, tile_size=0.8, base=surface(
    albedo=mix(grout, mix(glaze, clay, bare), face), roughness=mix(0.9, mix(0.07 + 0.16 * pool, 0.85, bare), face),
    height=0.6 * t.height + tilt * face + 0.05 * pool + 0.03 * d.height - 0.06 * bare))
