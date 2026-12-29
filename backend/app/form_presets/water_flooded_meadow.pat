# Flooded meadow, 1.2 m across: grass blades standing in shallow clear water, drowned turf below, tiny rings at the stems
level = 0.5        # water level
soil = fbm(freq=5, octaves=6, gain=0.6, seed=131)
a    = plants(density=(soil - 0.36).smoothstep(0, 0.16), habit="grass", count=420, size=0.15, leaf=0.008, fullness=0.2, upright=0.3, dead=0.25, lean=0.25, angle=60, seed=132)
b    = plants(habit="grass", count=1600, size=0.07, leaf=0.0035, fullness=0.25, upright=0.1, dead=0.5, lean=0.5, angle=20, seed=133)
r, q = tile_random(a.id, seed=134).value, tile_random(b.id, seed=135).value
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, seed=136)
rip  = warp(waves(shape="sine", freq=(7, 17)), amount=0.05, freq=4, octaves=3, seed=137)
under = mix(mix("#4f4630", "#6d6242", d.tone), mix(ramp(q, ["#4f5f2c", "#6d7a3c", "#7d7444"]), "#8d8055", b.dry), b.leaf)
lev  = 0.3
up   = lev + 0.05 + 0.6 * a.height
dry_ = a.leaf * (1 - 0.5 * level * (1 - a.tip) * (1 - a.height))
blade = mix(mix("#4d6b26", "#93ad4c", a.tip * 0.6 + 0.4 * r), "#c4b06a", a.dry)
wat  = mix(mix(under, blade, a.leaf * 0.5), "#5f7472", (0.25 + 0.55 * level + 0.5 * (0.5 - soil)).clamp())
men  = dry_.blur(0.004) * (1 - dry_)
col  = mix(wat, blade, dry_)
material(relief=0.045, tile_size=1.2, base=surface(albedo=col, roughness=mix(0.04 + 0.05 * rip, 0.55, dry_), height=mix(lev + 0.05 * rip + 0.12 * men, up + 0.06, dry_)))
