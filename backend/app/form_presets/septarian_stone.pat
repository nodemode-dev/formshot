# Septarian stone, 25 cm across: mud ball split like a turtle shell: brown plates, chocolate seams and honey calcite in the wide cracks

open_ = 0.5        # how wide the cracks gape
w = worley(scale=4, bend=0.35, seed=871)
v = worley(scale=10, bend=0.3, seed=872)
wide = 0.05 + 0.2 * open_
grow = fbm(freq=9, octaves=5, gain=0.55, seed=873)
e = min(w.border / (0.7 + 0.8 * grow), v.border * 1.4 + 0.12 * (tile_random(w.id, seed=874).value > 0.35) + 0.05)
gap = (wide * 0.62 - e).smoothstep(0, 0.012)
hem = (wide * 1.05 - e).smoothstep(0, 0.02) * (1 - gap)
mid = (wide * 0.2 - e).smoothstep(0, 0.02)
crys = worley(scale=60, stretch=2, bend=0.2, seed=875)
d = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=876)
own = tile_random(w.id, seed=877).value
mud = palette(colors=[(0, "#8e8069"), (0.5, "#a59678"), (0.85, "#776a56")], size=0.16, seed=878) * (0.9 + 0.25 * own)
calc = ramp(tile_random(crys.id, seed=879).value, ["#d99a2f", "#edc262", "#c97d22", "#f0d890"])
stone = mix(mix(mud, "#4a2d1e", hem), calc, gap)
stone = mix(stone, "#f0e6c8", mid * 0.6) * (0.66 + 0.68 * d.tone)
material(relief=0.003, tile_size=0.25, base=surface(albedo=stone, roughness=mix(0.4, 0.1, gap) + 0.12 * d.tone, height=0.5 + 0.1 * d.height + 0.12 * hem - 0.06 * gap))
