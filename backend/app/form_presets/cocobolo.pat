# Cocobolo, 35 cm across: orange and brick red with wild purple-black flames, dense and oily
black = 0.5  # how much black runs through it
fib  = aniso_noise(scale=(260, 4), octaves=4, gain=0.7, seed=5909)

flow = warp(fbm(freq=3, octaves=3, gain=0.5, seed=1195), amount=0.12, freq=2, octaves=3, seed=2257)
band = warp(aniso_noise(scale=(16, 1), octaves=3, gain=0.65, seed=704), amount=0.1, freq=2, octaves=4, seed=158)
hair = warp(aniso_noise(scale=(70, 2), octaves=3, gain=0.7, seed=4308), amount=0.1, freq=2, octaves=4, seed=8682)
hot  = ramp((0.5 * flow + 0.35 * hair + 0.25 * fib).clamp(), [(0.2, "#7d2a17"), (0.42, "#b04a22"), (0.62, "#d3712f"), (0.85, "#e09a4c")])
ink  = (0.7 * band + 0.3 * hair + 0.35 * black - 0.62).smoothstep(0, 0.14)
wood = mix(hot, mix("#271517", "#46201f", hair), ink * 0.92)
material(relief=0.0003, tile_size=0.35, base=surface(albedo=wood, roughness=0.13 + 0.09 * fib, height=0.5 + 0.07 * fib))
