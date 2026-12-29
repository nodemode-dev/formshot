# Ship antifouling, 2 m across: dull red bottom paint above the waterline of a dock, scrubbed pale in arcs, weed film, barnacle scars, blue old coat
foul = 0.5         # growth left on the hull
soft = fbm(freq=4, octaves=9, gain=0.69, seed=191)
scrub = scratches(count=70, bundle_size=26, bundle_width=0.05, fan=3, length=(0.12, 0.3), width=0.004, angle_spread=70, curve=0.9, profile="round", seed=198)
k    = peel_off(density=soft, amount=0.16, size=0.03, rough=0.8, seed=205)
k2   = peel_off(density=soft, amount=0.05, size=0.025, rough=0.8, seed=212)
b    = scatter(count=int(30 + 260 * foul), density=soft.smoothstep(0.35, 0.6), size=0.009, scale=(0.4, 1), profile="flat", softness=0.1, rough=0.6, outline="natural", seed=219)
rad  = (b.uv.x * b.uv.x + b.uv.y * b.uv.y).pow(0.5)
ringb = b.height.threshold(0.2) * rad.smoothstep(0.45, 0.6)
weed = (water_stains(length=0.6, strength=0.6, width=0.04, streaky=0.6, seed=226).out * 0.5 + soft - 0.72 + 0.4 * foul).smoothstep(0, 0.25)
seam = weld_seam(start=(0, 0.5), end=(1, 0.5), width=0.012, ripple_spacing=0.004, seed=233).height
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, bumps=0.2, seed=240)
red  = mix(mix("#7f3329", "#9d4a3c", 0.5 * d.tone + 0.5 * soft), "#c98a7a", scrub * 0.55)
col  = mix(mix(red, "#3d6a86", k.gone), "#7d8587", k2.gone)
col  = mix(mix(col, mix("#4d5a37", "#6f7a4b", d.tone), weed * 0.65), "#d9d3c4", ringb)
material(relief=0.006, tile_size=2, base=surface(albedo=col, metallic=0, roughness=0.72 + 0.14 * d.tone + 0.08 * weed, height=0.5 + 0.25 * seam - 0.05 * k.gone - 0.05 * k2.gone + 0.12 * ringb + 0.1 * d.height + 0.05 * weed))
