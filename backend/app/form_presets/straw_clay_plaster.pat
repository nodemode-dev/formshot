# Straw clay plaster, 60 cm across: ochre earth plaster rubbed smooth with long golden straws lying flat in it, glints and hair cracks
straw = 0.6        # how much straw shows
cracks = 0.3       # hair cracks
a    = scatter(count=420, shape="line", size=0.055, aspect=0.028, scale=(0.35, 1), profile="dome", seed=1241)
b    = scatter(count=1500, shape="line", size=0.02, aspect=0.04, scale=(0.3, 1), profile="dome", seed=1242)
own  = tile_random(a.id, seed=1243).value
d    = fine_detail(size=0.02, specks=0.6, pits=0.35, seed=1244)
rub  = warp(fbm(freq=6, octaves=7, gain=0.64, seed=1245), amount=0.03, freq=4, seed=1246)
crk  = fractures(mode="network", scale=5, width=0.0016, wiggle=0.6, branches=0.6, seed=1247).depth * cracks
oa   = a.height.smoothstep(0.02, 0.1) * (own - 0.95 + straw).smoothstep(0, 0.02) * (rub - 0.30).smoothstep(0, 0.12)
ob   = b.height.smoothstep(0.02, 0.1) * straw * 0.85
wall = mix("#a8783f", "#c99a5c", rub.levels(0.3, 0.7)) * (0.5 + d.tone)
wall = mix(wall, ramp(own, ["#c8a55c", "#e3cb8c", "#b28e4a"]) * (0.7 + 0.5 * a.height), oa)
wall = mix(mix(wall, "#dcc07c", 0.7 * ob), "#5e4224", 0.8 * crk)
material(relief=0.006, tile_size=0.6, base=surface(albedo=wall, roughness=0.9 - 0.25 * oa, height=0.4 * rub + 0.2 * oa * a.height + 0.1 * ob + 0.15 * d.height - 0.4 * crk))
