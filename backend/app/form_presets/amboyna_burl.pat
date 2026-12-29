# Amboyna burl, 35 cm across: flaming red-gold curls packed with tiny eyes, the most prized burl of dashboards and boxes
fire  = 0.55  # how red it is
eyes  = 0.5  # how many eyes
flow = vec2(fbm(freq=7, octaves=4, gain=0.5, seed=3225) - 0.5, fbm(freq=7, octaves=4, gain=0.5, seed=4175) - 0.5)
base = warp(fbm(freq=4, octaves=3, gain=0.5, seed=8157), by=flow, amount=0.16)
curl_ = 0.5 + 0.5 * sin(base * 6.2832 * 13)
silk = warp(fbm(freq=64, octaves=4, gain=0.8, seed=1924), by_slope=base, amount=0.03)
spot = scatter(count=int(150 + 700 * eyes), density=0.05 + 0.95 * base.smoothstep(0.45, 0.62), size=0.015, scale=(0.35, 1), softness=1, evenness=0.3, seed=2154)
cloud = fbm(freq=4, octaves=5, gain=0.55, seed=3424)
t    = (0.55 * curl_ + 0.2 * silk + 0.3 * cloud).clamp()
gold = ramp(t, [(0.2, "#a8622a"), (0.5, "#d0893f"), (0.85, "#eab769")])
red  = ramp(t, [(0.2, "#6f2413"), (0.5, "#ad4720"), (0.85, "#dc7d3c")])
wood = mix(gold, red, (cloud.smoothstep(0.3, 0.7) * 0.7 + fire - 0.35).clamp())
wood = mix(wood, "#46180d", spot.height.smoothstep(0.25, 0.7) * 0.8)
material(relief=0.0003, tile_size=0.35, base=surface(albedo=wood, roughness=0.1 + 0.08 * silk, height=0.5 + 0.08 * silk + 0.05 * curl_))
