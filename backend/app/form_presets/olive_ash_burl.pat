# Olive ash burl, 60 cm across: cream swirls stained with drifting olive-brown smoke, eddies of fine lines
smoke = 0.5  # how much dark stain
flow = vec2(fbm(freq=3, octaves=4, gain=0.5, seed=4450) - 0.5, fbm(freq=3, octaves=4, gain=0.5, seed=8552) - 0.5)
hill = warp(fbm(freq=3, octaves=3, gain=0.42, seed=2542), by=flow, amount=0.16)
line = 0.5 + 0.5 * sin(hill * 6.2832 * 15)
hair = 0.5 + 0.5 * sin(hill * 6.2832 * 45)
dust = fbm(freq=90, octaves=3, gain=0.8, seed=2867)
murk = warp(fbm(freq=3, octaves=6, gain=0.6, seed=2841), by=flow, amount=0.3)
stain = (murk + 0.4 * smoke - 0.2 + 0.12 * (line - 0.5)).smoothstep(0.45, 0.68)
pale = ramp(0.6 * line + 0.2 * hair + 0.2 * dust, [(0.1, "#b08d5c"), (0.5, "#d8bd90"), (0.9, "#eedfbf")])
dark = ramp(0.6 * line + 0.2 * hair + 0.2 * dust, [(0.1, "#4c3b24"), (0.5, "#7b6440"), (0.9, "#a58b5e")])
material(relief=0.0004, tile_size=0.6, base=surface(albedo=mix(pale, dark, stain), roughness=0.17 + 0.1 * dust, height=0.5 + 0.06 * line + 0.06 * dust))
