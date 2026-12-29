# Night-sky enamel, 60 cm across: deep blue and violet clouds under glass, dust lanes, stars of three sizes that give light
stars = 0.5        # number of stars
flow = vec2(fbm(freq=2, octaves=6, gain=0.55, seed=1) - 0.5, fbm(freq=2, octaves=6, gain=0.55, seed=2) - 0.5)
gas  = warp(fbm(freq=3, octaves=8, gain=0.58, seed=3), by=flow, amount=0.3)
gas2 = warp(fbm(freq=4, octaves=8, gain=0.6, seed=4), by=flow, amount=0.25)
lane = warp(fbm(freq=3, octaves=7, gain=0.6, mode="ridged", seed=5), by=flow, amount=0.2).smoothstep(0.65, 0.95)
sky  = ramp(gas, [(0.25, "#0f1433"), (0.45, "#23327a"), (0.6, "#5a3f9e"), (0.75, "#b0609c"), (0.9, "#f0b48a")])
sky  = mix(mix(sky, "#2b7f9e", gas2.smoothstep(0.55, 0.8) * 0.5), "#14121f", lane * 0.6)
s1   = scatter(density=gas, count=int(3000 * stars), size=0.0018, scale=(0.4, 1), softness=1, seed=6)
s2   = scatter(count=int(120 * stars), size=0.005, scale=(0.4, 1), softness=1, seed=7)
hue  = mix("#ffe0c0", "#cfe2ff", tile_random(s2.id, seed=8).value)
star = (s1.height.pow(2) * 0.8 + s2.height.pow(3) * 1.4).clamp()
material(relief=0.0006, tile_size=0.6, base=surface(albedo=mix(sky, "#fff6ea", star), roughness=0.05 + 0.03 * gas, height=0.5 + 0.14 * fbm(freq=9, octaves=2, seed=9), emissive=hue * star * 4 + sky * gas.smoothstep(0.5, 0.85) * 0.5))
