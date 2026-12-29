# Neon grid, 2 m across: gloss black tiles, cyan light in the joints, brighter pulses at the crossings, faint fingerprints
glow = 0.7         # brightness of the light
t    = tiles(count=(6, 6), gap=0.004, bevel=0.012, seed=1)
line = t.edge.smoothstep(0.82, 0.98)
cell = min(t.uv.x, 1 - t.uv.x) + min(t.uv.y, 1 - t.uv.y)
node_ = cell.smoothstep(0.16, 0.0)
soft = fbm(freq=4, octaves=7, gain=0.65, seed=2)
r    = tile_random(t.id, seed=3).value
fine = fbm(freq=100, octaves=3, gain=0.8, seed=4)
halo = line.blur(0.012)
black = mix("#24272c", "#33383f", 0.5 * r + 0.3 * fine + 0.2 * soft)
light = mix("#19c8e6", "#d8fbff", node_)
material(relief=0.004, tile_size=2.0, base=surface(albedo=mix(black, "#bdeef5", line), roughness=mix(0.1 + 0.22 * soft.smoothstep(0.45, 0.7), 0.4, line), height=t.height,
    emissive=light * (line * (3 + 5 * node_) + 0.35 * halo) * glow))
