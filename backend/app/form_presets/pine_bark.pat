# Scots pine bark, 50 cm across: jigsaw plates in thin fox-red flakes, dark cracks and beads of dried resin
resin = 0.35       # beads and runs of resin
p    = broken_plates(size=0.16, smallest=0.012, stretch=2, angle=90, stray=0.5, tilt=0.6, amount=0.9, small=0.6, ragged=0.7, worn=0.4, seed=1)
cr   = worley(scale=6, stretch=2, along="y", bend=0.9, seed=2)
gap  = warp(cr.border, amount=0.05, freq=6, octaves=4, seed=3).smoothstep(0.14, 0.01)
d    = fine_detail(id=p.id, size=0.03, specks=0.35, pits=0.2, cracks=0.2, seed=4)
r    = tile_random(p.id, seed=5).value
flake = ramp(r, [(0, "#7c4a30"), (0.3, "#a2643f"), (0.6, "#8d6a55"), (0.85, "#bd8259"), (1, "#69493a")]) * (0.5 + d.tone)
drop = scatter(density=gap.blur(0.02), count=int(260 * resin), size=0.012, scale=(0.3, 1), softness=1, seed=6)
run  = drop.height.smoothstep(0.15, 0.4)
col  = mix(mix(flake, "#2a1a12", gap * 0.85), mix("#c98a35", "#edcf8a", d.tone), run)
material(relief=0.04, tile_size=0.5, base=surface(albedo=col, roughness=mix(0.88, 0.2, run), height=0.75 * p.height - 0.55 * gap + 0.05 * d.height + 0.12 * drop.height))
