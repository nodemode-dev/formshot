# Gold in quartz, 6 cm across: bright leaves, wires and nuggets of native gold in cracks of milky quartz with rusty stains

gold = 0.5         # how rich the ore is
seam = fractures(mode="lines", count=4, angle=28, angle_spread=60, width=0.02, width_var=1, wiggle=0.7, branches=0.9, detail=18, branch_width=0.5, reach=0.12, rough=0.8, seed=3601)
near = (1 - seam.dist / 0.09).clamp()
leafy = fbm(freq=24, octaves=6, gain=0.7, seed=3602)
nug = colonies(density=near.pow(1.5), size=0.075, levels=3, amount=0.1 + 0.6 * gold, lobes=0.9, edge=1, follow=0.5, rim_width=0.008, seed=3603)
on = max(nug.mask, (seam.depth * (0.5 + gold) - 0.55 + 0.5 * leafy).smoothstep(0.2, 0.3))
milk = fbm(freq=4, octaves=8, gain=0.6, seed=3604)
plane_ = worley(scale=9, bend=0.2, seed=3605)
own = tile_random(plane_.id, seed=3606).value
d = fine_detail(size=0.02, specks=0.3, pits=0.06, seed=3607)
quartz = mix("#cbc7bf", "#efece6", 0.6 * milk + 0.4 * own)
rust = near * fbm(freq=8, octaves=7, gain=0.62, seed=3608).smoothstep(0.42, 0.68)
quartz = mix(quartz, "#a8642f", 0.65 * rust)
quartz = mix(quartz, "#a5a19a", 0.4 * (0.03 - plane_.border).smoothstep(0, 0.03)) * (0.8 + 0.4 * d.tone)
metal_ = mix("#cf9a34", "#f0d070", (0.3 + leafy * 0.9 * nug.height + 0.3 * d.tint).clamp())
stone = mix(quartz, metal_, on)
material(relief=0.03, tile_size=0.06, base=surface(albedo=stone, roughness=mix(0.2 + 0.12 * d.tone, 0.24 + 0.14 * leafy, on), height=0.35 + 0.2 * own + 0.1 * milk + 0.03 * d.height + on * (0.08 + 0.35 * nug.height * leafy), metallic=on))
