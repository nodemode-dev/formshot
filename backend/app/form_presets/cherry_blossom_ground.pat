# Fallen cherry blossom, 60 cm across: pale pink petals drifted over dark wet earth
drift = 0.6        # how thickly the petals lie
soft = fbm(freq=5, octaves=6, gain=0.6, seed=1)
a    = scatter(count=int(1100 * drift) + 50, shape="leaf", size=0.026, aspect=0.75, scale=(0.6, 1), softness=0.8, seed=2)
b    = scatter(count=int(1200 * drift) + 50, shape="leaf", size=0.025, aspect=0.75, scale=(0.6, 1), softness=0.8, seed=3)
r, q = tile_random(a.id, seed=4).value, tile_random(b.id, seed=5).value
on_a = a.height.smoothstep(0.03, 0.15)
on_b = b.height.smoothstep(0.03, 0.15)
d    = fine_detail(size=0.02, specks=0.4, pits=0.4, seed=6)
soil = mix("#2e251d", "#54463a", 0.5 * soft + 0.5 * d.tone)
pet  = mix(mix("#dfb3bb", "#f0dadb", q), mix("#e6bcc4", "#f3e4e3", r), on_a)
on   = max(on_a, on_b)
material(relief=0.012, tile_size=0.6, base=surface(albedo=mix(soil, pet, on), roughness=mix(0.75, 0.6, on), height=mix(0.3 * soft + 0.1 * d.height, 0.5 + 0.2 * b.height * on_b + 0.3 * a.height * on_a, on)))
