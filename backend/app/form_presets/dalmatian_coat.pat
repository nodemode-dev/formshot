# Dalmatian coat, 50 cm across: black spots of every size and small flecks on short white hair
flecks = 0.5       # small flecks between the spots
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=361) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=362) - 0.5))
hair = warp(aniso_noise(scale=(230, 26), octaves=3, gain=0.75, seed=363), by=flow, amount=0.05)
tuft = warp(aniso_noise(scale=(46, 17), octaves=3, gain=0.6, seed=364), by=flow, amount=0.05)

big  = scatter(count=46, evenness=0.45, size=0.058, scale=(0.25, 1), value=(1, 1), outline="natural", rough=0.35, profile="flat", softness=0.05, seed=365).height
mid  = scatter(count=60, evenness=0.4, size=0.02, scale=(0.4, 1), value=(1, 1), outline="natural", rough=0.4, profile="flat", softness=0.1, seed=366).height
tiny = scatter(count=500, size=0.0055, scale=(0.4, 1), value=(0.6, 1), outline="natural", profile="flat", softness=0.2, seed=367).height * flecks
mark = warp(max(max(big, mid), tiny), by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.014)
white = mix("#cfc8ba", "#f0ece2", 0.6 * tuft + 0.4 * hair)
col  = mix(white, mix("#262424", "#4a4644", hair), mark.smoothstep(0.25, 0.7))
material(relief=0.006, tile_size=0.5, base=surface(albedo=col * (0.8 + 0.25 * hair), roughness=0.5 + 0.2 * hair, height=0.5 * hair + 0.4 * tuft))
