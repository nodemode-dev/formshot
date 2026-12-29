# Sand-float stucco, 60 cm across: swirls of the float in warm ivory, dragged grit lines, fine map cracks
swirl = 0.6        # how clearly the float marks show
arc  = scratches(count=420, bundle_size=5, bundle_width=0.02, length=(0.06, 0.18), width=0.0028, angle_spread=180, curve=1.0, profile="round", seed=1)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=2)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=3)
crk  = fractures(mode="network", scale=5, width=0.0014, wiggle=0.6, branches=0.6, seed=4).depth
d    = fine_detail(size=0.015, specks=0.6, pits=0.35, seed=5)
col  = mix("#cdb893", "#e8d8b8", 0.5 * soft + 0.5 * d.tone) * (0.85 + 0.25 * sand)
material(relief=0.005, tile_size=0.6, base=surface(albedo=mix(col, "#8a7754", max(crk.smoothstep(0.3, 0.7) * 0.6, arc * 0.18)), roughness=0.92, height=0.35 * soft + 0.35 * sand - 0.3 * swirl * arc - 0.25 * crk + 0.12 * d.height))
