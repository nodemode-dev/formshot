# Suncups, 3 m across: old summer snow melted into close bowls with sharp rims, grey dust gathered along the edges
dirty = 0.5        # dust on the rims
w    = worley(scale=8, bend=0.2, jitter=0.85, seed=41)
q    = tile_random(w.id, seed=42).value
bowl = (w.f1 * 1.2).clamp().pow(1.7)
rim  = (0.1 - w.border).smoothstep(0, 0.1)
grit = fbm(freq=110, octaves=5, gain=0.95, seed=43)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=44)
spk  = scatter(density=0.15 + 0.85 * rim, count=1500, size=0.0028, scale=(0.3, 1), rough=0.8, seed=45).height
al   = (soft - 0.62).smoothstep(0, 0.12)
col  = mix("#c2d3df", "#f0f0ec", (0.7 * bowl + 0.35 * grit).smoothstep(0.1, 0.8))
col  = mix(col, "#9a8d7c", rim * dirty * (0.3 + 0.9 * grit) * 0.8)
col  = mix(mix(col, "#dba9a2", al * 0.35), "#4a423a", spk.smoothstep(0.2, 0.5) * 0.8)
material(relief=0.085, tile_size=3, base=surface(albedo=col, roughness=0.55 + 0.25 * grit, height=0.8 * bowl * (0.8 + 0.3 * q) + 0.15 * soft + 0.03 * grit))
