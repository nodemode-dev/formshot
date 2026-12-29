# Alabaster, 80 cm across: milky, softly glowing stone with smoky brown veils and thread veins under a waxy skin

smoke = 0.65       # brown veils
glow = 0.35        # light inside the stone
flow = vec2(fbm(freq=2, octaves=6, gain=0.55, seed=601) - 0.5, fbm(freq=2, octaves=6, gain=0.55, seed=602) - 0.5)
veil = warp(fbm(freq=2, octaves=5, gain=0.5, mode="ridged", seed=603), by=flow, amount=0.4)
thread = warp(fbm(freq=5, octaves=7, gain=0.55, mode="ridged", seed=604), by=flow, amount=0.3)
milk = fbm(freq=5, octaves=8, gain=0.6, seed=605)
clot = colonies(size=0.06, amount=0.45, lobes=0.6, edge=0.7, texture="smooth", rim_width=0.02, seed=606)
d = fine_detail(size=0.02, specks=0.12, pits=0.02, seed=607)
body = ramp(milk, [(0.25, "#d2bd9f"), (0.5, "#e7dac4"), (0.75, "#f0e8da")])
body = mix(body, "#f0ebe0", 0.5 * clot.height * clot.mask)
stone = mix(body, "#95704c", smoke * (1.1 * veil.smoothstep(0.55, 0.92)))
stone = mix(stone, "#5f3f29", (smoke * 1.5 * thread.smoothstep(0.72, 0.92) * veil.smoothstep(0.25, 0.6)).clamp()) * (0.82 + 0.36 * d.tone)
material(relief=0.0006, tile_size=0.8, base=surface(albedo=stone, roughness=0.24 + 0.08 * milk, height=0.5 + 0.08 * d.height, emissive=stone * glow * 0.16 * (1 - veil)))
