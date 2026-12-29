# Red planet blueberries, 1.2 m across: grey iron beads strewn over cracked rusty bedrock slabs and fine red dust
beads = 0.5        # how many beads lie there
f    = fractures(mode="network", scale=5, width=0.02, width_var=0.7, wiggle=0.25, branches=0.3, rough=0.4, seed=391)
lam  = broken_plates(size=0.2, smallest=0.02, stretch=1.6, stray=0.4, tilt=0.4, amount=0.7, small=0.3, seed=392)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=393)
fine = fbm(freq=110, octaves=5, gain=0.95, seed=394)
d    = fine_detail(id=f.id, size=0.03, specks=0.35, pits=0.5, seed=395)
rip  = warp(waves(shape="sine", freq=(7, 15)), amount=0.05, freq=4, octaves=3, seed=396)
bed  = 0.55 + 0.22 * lam.height + 0.05 * d.height - 0.45 * f.depth
dus  = 0.4 + 0.42 * soft + 0.03 * rip + 0.012 * fine
on   = (bed - dus).smoothstep(0, 0.02)
b    = scatter(density=0.25 + 0.75 * (1 - on), count=int(200 + 2400 * beads), size=0.0085, scale=(0.45, 1), profile="dome", softness=1, outline="clean", rough=0, value=(0.8, 1), seed=397)
r    = tile_random(b.id, seed=398).value
bo   = b.height.smoothstep(0.02, 0.15)
slab = palette(id=f.id, colors=[(0, "#b5744f"), (0.5, "#c98d66"), (1, "#a4623f")], size=0.14, seed=399) * (0.55 + 0.9 * d.tone)
dst  = mix("#8f4a2e", "#b0653f", 0.5 * fine + 0.5 * rip)
be   = ramp(r, ["#5a5a63", "#74747c", "#6b5f5e"]) * (0.7 + 0.45 * b.height)
material(relief=0.035, tile_size=1.2, base=surface(albedo=mix(mix(dst, slab, on), be, bo), roughness=mix(0.94, 0.45, bo), height=max(bed, dus) + 0.24 * b.height.pow(0.6) * bo))
