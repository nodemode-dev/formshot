# Peeling clear coat, 90 cm across: car lacquer dying in the sun, glossy islands with white torn edges over dull chalky blue, spreading from the middle
dead = 0.5         # how far the lacquer has gone
soft = warp(fbm(freq=3, octaves=4, gain=0.5, seed=187), amount=0.05, freq=5, octaves=4, seed=194)
rag  = fbm(freq=30, octaves=6, gain=0.72, seed=201)
f    = soft + 0.12 * (rag - 0.5)
at   = 0.66 - 0.3 * dead
gone = (f - at).smoothstep(0, 0.006)
edge = (f - at + 0.028).smoothstep(0, 0.022) * (1 - gone)
isl  = colonies(density=gone, size=0.03, amount=0.25, lobes=0.6, edge=0.6, texture="smooth", seed=208).mask * gone
on   = max(1 - gone, isl)
fl   = tile_random(worley(scale=230, seed=215).id, seed=222).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.15, seed=229)
blue = mix("#27508f", "#4474b4", 0.6 * fl + 0.4 * soft)
chalk = mix(mix("#7f9cbd", "#a5b9cf", d.tone), "#c6d0da", rag * 0.5)
peel = fbm(freq=40, octaves=2, gain=0.4, seed=236)
lift = max(edge, isl * 0.4)
material(relief=0.002, tile_size=0.9, base=surface(albedo=mix(chalk, mix(blue, "#e6e9ea", (lift * (0.5 + 0.6 * rag)).clamp()), on), metallic=0, roughness=mix(0.78 + 0.1 * d.tone, 0.07 + 0.35 * lift, on), height=0.5 + 0.2 * on + 0.12 * edge + 0.03 * peel * on + 0.05 * d.height * (1 - on)))
