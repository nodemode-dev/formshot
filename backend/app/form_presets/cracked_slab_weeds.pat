# Cracked slabs with weeds, 3 m across: abandoned concrete yard, broken heaved slabs, dandelions and grass growing out of every crack and joint
cracks = 0.55      # broken slabs
weeds = 0.55       # how much grows
t    = tiles(count=(2, 2), gap=0.008, bevel=0.003, height_var=0.4, wear=0.6, seed=1991)
c0   = crack_line(start=(0.1, 0.15), end=(0.9, 0.85), count=(2, 2), chance=1, jitter=1, width=0.006, wiggle=0.7, branches=4, branch_length=0.2, jagged=0.7, spall=0.5, sub_branches=1, seed=1992)
k    = crack_open(c0.depth.clamp(0, 1) * (0.3 + cracks), width=0.007, crumb=0.008, reach=0.05, web=0.6, seed=1993)
gap  = t.height.smoothstep(0.3, 0.05)
own  = tile_random(t.id, seed=1994).value
d    = fine_detail(id=t.id, size=0.02, specks=0.55, pits=0.4, seed=1995)
soft = fbm(freq=4, octaves=9, gain=0.67, seed=1996)
wall = mix("#8f8a7f", "#b0aa9c", 0.5 * own + 0.5 * soft) * (0.5 + d.tone)
wall = mix(wall, "#6e6553", 0.6 * soft.smoothstep(0.5, 0.78))
soil = "#4f4333" * (0.5 + d.tint)
wall = mix(mix(wall, "#c4bdae" * (0.5 + d.tone), 0.7 * k.chip), soil, max(gap, k.open))
near = (max(gap, k.open).blur(0.005) * 3.5).clamp()
gr1  = plants(density=near * (0.15 + 0.85 * weeds), habit="grass", count=9000, size=0.045, leaf=0.0024, fullness=0.25, dead=0.3, seed=1997)
ro   = plants(density=near * weeds, habit="rosette", count=1100, size=0.05, leaf=0.008, fullness=0.5, dead=0.1, seed=1998)
o1   = gr1.height.smoothstep(0.05, 0.12)
o3   = ro.height.smoothstep(0.05, 0.12)
wall = mix(wall, mix("#5c7030", "#b8a963", gr1.dry) * (0.45 + 0.7 * gr1.leaf), o1)
wall = mix(wall, mix("#4c6a2b", "#83a04a", ro.leaf) * (0.7 + 0.5 * tile_random(ro.id, seed=1999).value), o3)
material(relief=0.015, tile_size=3, base=surface(albedo=wall, roughness=0.92, height=0.65 * t.height - 0.35 * max(k.open, gap) - 0.2 * k.chip + 0.08 * d.height + 0.3 * max(gr1.height * o1, ro.height * o3)))
