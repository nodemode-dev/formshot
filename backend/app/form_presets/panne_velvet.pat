# Panne velvet, 50 cm across: pile pressed flat one way, wet-looking shine in broad ripples, peacock blue stretch cloth
gloss = 0.7        # shine of the pressed pile
flow = vec2(fbm(freq=3, octaves=2, gain=0.5, seed=835) - 0.5, fbm(freq=2, octaves=2, gain=0.5, seed=665) - 0.5)
fold = warp(waves(shape="sine", freq=(2, 2)), by=flow, amount=0.34)
rip  = warp(aniso_noise(scale=(5, 14), octaves=4, gain=0.55, seed=314), by=flow, amount=0.3)
nap  = warp(aniso_noise(scale=(160, 24), octaves=4, gain=0.85, seed=601), by=flow, amount=0.05)
fine = fbm(freq=128, octaves=3, gain=1.0, seed=418)
lit  = (0.55 * fold + 0.6 * rip - 0.1).smoothstep(0.2, 0.8)
body = ramp((0.75 * lit + 0.25 * nap).clamp(), [(0, "#0e2f45"), (0.45, "#15607c"), (0.75, "#3f9fb4"), (1, "#a4dbe0")]) * (0.9 + 0.2 * fine)
material(relief=0.03, tile_size=0.5, base=surface(albedo=body, roughness=0.62 - 0.4 * gloss * lit + 0.1 * nap, height=0.6 * fold + 0.35 * rip + 0.03 * nap))
