# Fresh reed thatch, 1 m across: golden stems packed tight, laid in trimmed courses
courses = 4        # rows of trimmed reed (2 to 8)
uneven = 0.5       # ragged ends
stem = aniso_noise(scale=(170, 5), octaves=4, gain=0.7, seed=1)
clump = aniso_noise(scale=(36, 3), octaves=4, gain=0.6, seed=2)
rag  = aniso_noise(scale=(120, 2), octaves=2, gain=0.6, seed=3)
at   = tiles(count=(1, courses), gap=0, bevel=0, align="edge").uv.y
edge = (at + 0.12 * uneven * (rag - 0.5)).clamp()
step = 0.25 + 0.75 * edge
shade = (edge - 0.0).smoothstep(0, 0.12)
tone = (0.5 * stem + 0.35 * clump + 0.15 * rag).clamp()
col  = ramp(tone, [(0.15, "#7a5a2c"), (0.4, "#b08c4b"), (0.65, "#cfae6c"), (0.9, "#e6cf98")])
col  = mix(col, "#e8d6a8", edge.smoothstep(0.9, 0.98) * 0.5) * (0.45 + 0.55 * shade)
material(relief=0.06, tile_size=1, base=surface(albedo=col, roughness=0.84, height=0.6 * step + 0.25 * stem + 0.15 * clump))
