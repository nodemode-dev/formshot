# Watermelon, 20 cm across: sugary red flesh in grainy cells, wet, black seeds in hollows with pale halos
seeds_ = 0.5       # number of seeds
w    = worley(scale=44, bend=0.8, stretch=2, seed=1)
cell = w.border.smoothstep(0, 0.35)
r    = tile_random(w.id, seed=2).value
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3)
s    = scatter(count=int(14 + 50 * seeds_), shape="disc", size=0.02, scale=(0.75, 1), evenness=0.85, profile="dome", softness=1, value=(0.8, 1), rough=0.1, seed=4)
on   = s.height.smoothstep(0.12, 0.2)
halo = on.blur(0.012).auto_levels()
flesh = ramp(0.45 * cell + 0.35 * soft + 0.2 * r, [(0.1, "#b8202e"), (0.4, "#d93a43"), (0.7, "#ec6a66"), (1, "#f7a79a")])
flesh = mix(flesh, "#f2b9a4", halo * 0.4)
seed_ = mix("#211512", "#4a3024", fbm(freq=60, octaves=4, gain=0.7, seed=5))
material(relief=0.024, tile_size=0.2, base=surface(albedo=mix(flesh, seed_, on), roughness=mix(0.16 + 0.2 * cell, 0.22, on), height=0.4 * cell + 0.25 * soft + 0.08 * r - 0.25 * halo + 0.5 * s.height))
