# Painted faux marble, 90 cm across: theatre marbling, clouds sponged in green-black, white veins laid with a feather, crossing and forking
veins = 0.55       # number of feathered veins
cloud = palette(colors=["#24382f", "#31503f", "#1f2c29", "#4a6a55", "#2a4239"], size=0.3, detail=0.5, grain=0, seed=55)
f1   = fractures(mode="network", scale=4, width=0.007, width_var=1, wiggle=1, branches=0.4, detail=14, branch_width=0.5, rough=0.3, seed=62)
f2   = fractures(mode="lines", count=4, angle=60, angle_spread=50, width=0.005, width_var=1, wiggle=1, branches=0.8, detail=22, reach=0.16, rough=0.3, seed=69)
skip = fbm(freq=7, octaves=6, gain=0.65, seed=76)
v    = max(f1.depth * (skip - 0.62 + 0.4 * veins).smoothstep(0, 0.12), f2.depth * (skip - 0.5 + 0.3 * veins).smoothstep(0, 0.12) * 0.9)
haze = max(f1.depth, f2.depth).blur(0.012) * skip
brush = aniso_noise(scale=(160, 12), octaves=3, gain=0.75, seed=83)
dots = scatter(count=300, size=0.003, scale=(0.2, 1), softness=0.5, seed=90).height * (skip - 0.45).smoothstep(0, 0.1)
material(relief=0.0007, tile_size=0.9, base=surface(albedo=mix(mix(cloud * (0.9 + 0.2 * brush), "#9fb5a2", (haze * 1.1).clamp()), "#efece2", max(v, 0.7 * dots)), metallic=0, roughness=0.13 + 0.12 * brush, height=0.5 + 0.15 * v + 0.12 * brush))
