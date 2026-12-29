# Flamed pink granite, 60 cm across: a paving face burst open by fire, crystals standing up between flat scars
flame = 0.6        # how rough the fire left it
w    = worley(scale=48, bend=0.5, seed=1)
v    = worley(scale=100, bend=0.5, seed=2)
r, s = tile_random(w.id, seed=3).value, tile_random(v.id, seed=4).value
scar = worley(scale=20, bend=0.4, seed=5)
q    = tile_random(scar.id, seed=6).value
d    = fine_detail(size=0.012, specks=0.5, pits=0.25, seed=7)
stone = ramp(r, [(0, "#b98474"), (0.4, "#cfa08e"), (0.62, "#a9a29a"), (0.8, "#8b5f53")], interpolation="constant")
stone = mix(stone, "#2b2a2b", (0.16 - s).smoothstep(0, 0.01)) * (0.5 + d.tone)
rise = 0.35 * r * w.border.smoothstep(0, 0.2) + 0.3 * q + 0.15 * s
material(relief=0.006, tile_size=0.6, base=surface(albedo=stone, roughness=0.76 + 0.12 * d.tone, height=0.2 + flame * rise + 0.12 * d.height))
