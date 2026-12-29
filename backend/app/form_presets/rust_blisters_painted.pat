# Rust blisters under paint, 40 cm across: grey-green machine paint lifted into domes by the rust below, some burst open into brown layered scabs
burst = 0.4        # share of blisters that have burst
b    = scatter(count=130, size=0.06, scale=(0.15, 1), profile="dome", softness=0.6, rough=0.5, outline="natural", evenness=0.3, seed=463)
r    = tile_random(b.id, seed=470).value
dome = warp(b.height, amount=0.005, freq=20, octaves=4, seed=477)
rag  = fbm(freq=34, octaves=5, gain=0.7, seed=484)
open_ = (dome + 0.5 * (rag - 0.5) - 0.45).smoothstep(0, 0.03) * (burst * 1.2 - r).smoothstep(0, 0.02)
gone = open_.threshold(0.5)
run  = trickle(gone, length=0.16, spacing=0.006, chance=0.6, width=0.006, seed=491)
f    = broken_plates(size=0.03, smallest=0.005, stretch=1, stray=1, tilt=0.3, amount=1, seed=498)
d    = fine_detail(size=0.02, specks=0.4, pits=0.25, seed=505)
soft = fbm(freq=4, octaves=8, gain=0.67, seed=512)
paint = mix(mix("#7f8f84", "#9cab9f", 0.5 * soft + 0.5 * d.tone), "#8a5a3c", max(run.out * 0.8, open_.blur(0.012).auto_levels() * 0.5))
rust = palette(id=f.id, colors=["#4c2a1c", "#7b4527", "#a5673a", "#613722"], size=0.03, seed=519) * (0.55 + 0.9 * d.tone)
material(relief=0.045, tile_size=0.4, base=surface(albedo=mix(paint, rust, gone), metallic=0, roughness=mix(0.34 + 0.14 * d.tone + 0.25 * run.out, 0.93, gone), height=0.3 + 0.6 * dome * (1 - gone) + gone * (0.12 + 0.3 * f.height) + 0.03 * d.height))
