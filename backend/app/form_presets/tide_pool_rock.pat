# Tide pools, 2 m across: rough shore rock with clear pools, pink coralline crust, green weed film and white barnacle rash
tide = 0.5         # water level in the pools
big  = fbm(freq=2, octaves=4, gain=0.42, seed=221).auto_levels()
rock = fbm(freq=10, octaves=8, gain=0.62, mode="ridged", seed=222)
d    = fine_detail(size=0.02, specks=0.4, pits=0.6, cracks=0.4, seed=223)
h    = 0.85 * big + 0.13 * rock + 0.04 * d.height
lev  = 0.3 + 0.36 * tide
dep  = (lev - h)
wat  = dep.smoothstep(-0.004, 0.006)
pink = colonies(density=dep.smoothstep(-0.06, 0.03) * dep.smoothstep(0.35, 0.05), size=0.05, levels=3, amount=0.8, texture="cracked", seed=224)
weed = colonies(density=dep.smoothstep(-0.2, -0.05), size=0.06, levels=3, amount=0.45, porosity=0.4, seed=225)
bar  = scatter(density=(h - lev - 0.02).smoothstep(0, 0.1) * fbm(freq=6, octaves=5, gain=0.6, seed=226).smoothstep(0.45, 0.6), count=3800, size=0.0062, scale=(0.4, 1), profile="cone", rough=0.5, seed=227)
st   = palette(colors=[(0, "#5b554d"), (0.5, "#736b60"), (0.8, "#8a7a66"), (1, "#484541")], size=0.14, seed=228) * (0.5 + d.tone)
st   = mix(st, mix("#4c5a2a", "#76803a", d.tint), weed.mask * 0.8)
st   = mix(st, mix("#b06f86", "#d7a3ae", pink.interior), pink.mask * 0.85)
st   = mix(st, "#cfc9ba", bar.height.smoothstep(0.05, 0.2) * 0.9)
und  = mix(st, "#2a5f62", 0.2 + 0.7 * dep.smoothstep(0, 0.25))
material(relief=0.07, tile_size=2, base=surface(albedo=mix(st, und, wat), roughness=mix(0.82, 0.04, wat), height=max(h + 0.05 * bar.height + 0.02 * weed.mask, lev)))
