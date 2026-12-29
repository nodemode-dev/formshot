# Astrakhan lambskin, 15 cm across: tight glossy black scrolls and loops curled flat against the hide
gloss = 0.6        # silky shine
flow = vec2(fbm(freq=6, octaves=2, gain=0.4, seed=541) - 0.5, fbm(freq=6, octaves=2, gain=0.4, seed=542) - 0.5)
hill = warp(fbm(freq=6, octaves=1, seed=543), by=flow, amount=0.09)
wind = 0.5 + 0.5 * sin(hill * 6.2832 * 6.5)
roll = (wind * 1.15).clamp().pow(0.55)
side = 0.5 + 0.5 * sin(hill * 6.2832 * 52)
lace = warp(fbm(freq=70, octaves=3, gain=0.7, mode="ridged", seed=544), by=flow, amount=0.05)
hair = 0.5 * side + 0.5 * lace
soft = fbm(freq=4, octaves=5, gain=0.55, seed=545)
col  = ramp(0.6 * roll + 0.3 * hair + 0.2 * soft, [(0.1, "#242124"), (0.5, "#423d42"), (0.8, "#6d6670"), (1, "#948d98")])
material(relief=0.045, tile_size=0.15, base=surface(albedo=col, roughness=(0.66 - 0.4 * gloss * roll + 0.15 * hair).clamp(0.1, 1), height=0.85 * roll + 0.12 * hair * roll + 0.1 * soft))
