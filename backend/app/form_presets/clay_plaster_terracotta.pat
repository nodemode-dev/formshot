# Clay plaster, 1.2 m across: dried into a wide net of cracks, chopped straw in it
age   = 0.35       # stains and wear
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=1)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=2)
fine = fbm(freq=110, octaves=5, gain=0.92, seed=3)
st   = scratches(count=600, length=(0.008, 0.035), width=0.0022, angle_spread=180, curve=0.4, profile="round", seed=4)
crk  = fractures(mode="network", scale=6, width=0.007, wiggle=0.5, branches=0.3, seed=15).depth
coat = ramp((0.5 * soft + 0.5 * d.tone).clamp(), [(0.0, "#a05a3d"), (0.33, "#b0694a"), (0.67, "#c07c5b"), (1.0, "#cf9070")]) * (0.75 + 0.5 * d.tone)
coat = mix(coat, "#d9c08f", st.smoothstep(0.3, 0.7) * 0.6)
coat = mix(coat, "#4d2a1c", crk.smoothstep(0.2, 0.7) * 0.85)
coat = mix(coat, "#5f564a", soft.smoothstep(0.55, 0.85) * age * 0.6)
material(relief=0.004, tile_size=1.2, base=surface(albedo=coat, roughness=0.9 + 0.08 * d.tone, height=0.4 * fine + 0.35 * soft + 0.15 * st - 0.5 * crk))
