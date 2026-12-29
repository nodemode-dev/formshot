# Map-cracked concrete, 2 m across: old dam wall eaten from inside, a net of cracks with brown rims and white gel, pop-outs and bleached plates
cracks = 0.6       # how far the cracks have opened
stain = 0.5        # brown stains along them
f    = fractures(mode="network", scale=7, width=0.004, width_var=0.8, wiggle=0.6, branches=0.8, rough=0.8, seed=1091)
k    = crack_open(f.depth, width=0.002 + 0.004 * cracks, crumb=0.006, reach=0.05, web=0.8, crooked=0.6, seed=1092)
plate = tile_random(f.id, seed=1093).value
pop  = colonies(size=0.02, amount=0.1, levels=2, rim_width=0.004, seed=1094)
d    = fine_detail(size=0.025, specks=0.4, pits=0.4, seed=1095)
soft = fbm(freq=4, octaves=9, gain=0.66, seed=1096)
wall = mix("#96918a", "#b0aaa0", soft.levels(0.3, 0.7)) * (0.55 + 0.9 * d.tone)
near = k.dist.smoothstep(0.03, 0.002) * fbm(freq=9, octaves=8, gain=0.7, seed=1098).smoothstep(0.3, 0.65)
gel  = k.dist.smoothstep(0.009, 0.002) * fbm(freq=16, octaves=7, gain=0.7, seed=1099).smoothstep(0.5, 0.62)
wall = wall * (0.86 + 0.28 * plate)
wall = mix(wall, "#6b553c", 0.75 * stain * near)
wall = mix(wall, "#e3dfd4", 0.75 * gel)
wall = mix(mix(wall, "#c5bdae" * (0.5 + d.tone), pop.mask), "#3a342d", 0.85 * k.open)
material(relief=0.012, tile_size=2, base=surface(albedo=wall, roughness=0.92 - 0.2 * gel, height=0.6 * k.height + 0.12 * plate + 0.1 * d.height - 0.25 * pop.mask * pop.height + 0.05 * gel))
