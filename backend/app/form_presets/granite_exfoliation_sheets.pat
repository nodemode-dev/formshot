# Exfoliation sheets, 12 m across: great curved shells of granite peeling off a smooth dome, thin broken edges stepping over each other
peel = 0.6         # how thick the shells are
s    = broken_plates(size=0.35, smallest=0.1, stretch=1.7, angle=285, stray=0.25, tilt=0.45, amount=0.75, small=0.12, patchy=0.3, ragged=0.35, worn=0.2, scars=0, seed=211)
swell = fbm(freq=2, octaves=2, gain=0.4, seed=213)
crk  = fractures(mode="network", scale=5, width=0.003, wiggle=0.5, branches=0.2, seed=214).depth
run  = trickle(max(s.gap, s.lip.smoothstep(0.6, 0.9) * 0.6), length=0.32, seed=215)
d    = fine_detail(id=s.id, size=0.015, specks=0.9, pits=0.3, seed=216)
soft = fbm(freq=5, octaves=8, gain=0.66, seed=217)
st   = palette(id=s.id, colors=[(0, "#b5aca0"), (0.4, "#c4bbae"), (0.7, "#bb9f89"), (1, "#a69e95")], size=0.2, speckle=0.35, seed=218) * (0.55 + 0.85 * d.tone)
st   = mix(st, "#5a5752", max(run * 0.6, (soft - 0.6).smoothstep(0, 0.1) * 0.45))
st   = mix(st, "#dccab4", s.scar * 0.5)
material(relief=0.085, tile_size=12, base=surface(albedo=mix(st, "#3a3632", max(crk * 0.7, s.gap * 0.6)), roughness=0.88, height=peel * 1.1 * s.height + 0.5 * swell - 0.12 * crk + 0.02 * d.height))
