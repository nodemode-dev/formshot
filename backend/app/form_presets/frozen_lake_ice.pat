# Black lake ice, 2 m across: clear depth with white fracture planes, trapped bubbles in stacks, a dusting of wind-blown snow
snow = 0.3         # snow blown over the ice
c1   = fractures(mode="lines", count=5, angle=30, angle_spread=140, strands=2, width=0.006, width_var=0.8, wiggle=0.4, branches=0.8, reach=0.18, rough=0.3, seed=1)
c2   = fractures(mode="network", scale=7, width=0.002, width_var=0.7, wiggle=0.35, branches=0.7, rough=0.2, seed=2)
veil = (0.05 - c1.dist).smoothstep(0, 0.05) * fbm(freq=14, octaves=7, gain=0.68, seed=3).smoothstep(0.35, 0.65)
bub  = scatter(count=260, size=0.02, scale=(0.1, 1), softness=0.4, profile="flat", evenness=0.1, seed=4)
br   = tile_random(bub.id, seed=5).value
deep = fbm(freq=3, octaves=7, gain=0.6, seed=6)
drift = warp(fbm(freq=4, octaves=8, gain=0.66, seed=7), amount=0.08, freq=3, octaves=3, seed=8)
pow_ = (drift - 0.78 + 0.45 * snow).smoothstep(0, 0.12)
ice  = ramp(deep, [(0.25, "#1d3a45"), (0.5, "#2c5563"), (0.75, "#4f8390")])
ice  = mix(ice, "#d9e8ec", max(max(c1.depth.smoothstep(0.1, 0.6) * 0.85, c2.depth.smoothstep(0.2, 0.7) * 0.5), max(veil * 0.45, bub.height.smoothstep(0.2, 0.6) * (0.2 + 0.6 * br))))
grit = fbm(freq=128, octaves=4, gain=1.0, seed=9)
material(relief=0.006, tile_size=2.0, base=surface(albedo=mix(ice, mix("#d5dde0", "#f1f4f4", grit), pow_), roughness=mix(0.05 + 0.25 * c1.depth, 0.78, pow_), height=0.4 + 0.1 * deep - 0.12 * c1.depth + pow_ * (0.3 + 0.15 * grit)))
