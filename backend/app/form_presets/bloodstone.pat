# Bloodstone, 8 cm across: deep green chalcedony spattered with blood-red drops and streaks, darker clouds and grey glassy windows

drops_ = 0.55      # how much red there is
cloud = warp(fbm(freq=4, octaves=7, gain=0.6, seed=2301), amount=0.05, freq=5, seed=2302)
spots_ = colonies(density=cloud.smoothstep(0.35, 0.6), size=0.05, levels=4, amount=0.12 + 0.5 * drops_, lobes=0.7, edge=0.8, follow=0.2, seed=2303)
d = fine_detail(size=0.02, specks=0.35, pits=0.04, seed=2304)
fib = fbm(freq=26, octaves=6, gain=0.7, seed=2305)
green = ramp(0.6 * cloud + 0.4 * fib, [(0.25, "#1f3a2c"), (0.42, "#2c5a43"), (0.56, "#437a5c"), (0.75, "#75a182")])
green = mix(green, "#7f8f8a", 0.55 * (cloud - 0.6).smoothstep(0, 0.12))
red = mix("#8a1c1c", "#cf3f33", 0.5 * spots_.random + 0.5 * fib)
stone = mix(green, red, spots_.mask * (0.75 + 0.25 * spots_.interior)) * (0.76 + 0.48 * d.tone)
material(relief=0.0004, tile_size=0.08, base=surface(albedo=stone, roughness=0.07 + 0.06 * d.tone, height=0.5 + 0.06 * d.height))
