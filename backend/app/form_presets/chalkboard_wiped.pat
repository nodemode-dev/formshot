# Chalkboard, 1.2 m across: green-black slate paint, wiped chalk in broad arcs, ghosts of writing, dust along the strokes
dust = 0.5         # how badly it was wiped
arc  = scratches(count=60, bundle_size=10, bundle_width=0.09, length=(0.25, 0.5), width=0.008, angle_spread=70, curve=0.7, profile="round", taper=0.4, seed=1)
ghost = scratches(count=170, length=(0.01, 0.05), width=0.003, angle_spread=180, curve=1.0, breakup=0.2, seed=2)
soft = fbm(freq=4, octaves=8, gain=0.66, seed=3)
grain = fbm(freq=128, octaves=5, gain=1.0, seed=4)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=5)
board = mix("#263630", "#34463f", 0.6 * d.tone + 0.4 * soft)
chalk = (0.45 * arc + 0.35 * soft + 0.25 * ghost).smoothstep(0.15, 0.85) * grain.smoothstep(0.25, 0.75) * dust
material(relief=0.0025, tile_size=1.2, base=surface(albedo=mix(board, "#c5cbc4", chalk * 0.75), roughness=0.74 + 0.18 * chalk + 0.06 * d.tone, height=0.4 + 0.3 * grain + 0.12 * d.height + 0.1 * chalk))
