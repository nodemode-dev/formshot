# Slickenside, 50 cm across: polished fault plane with dead straight grooves, small steps and fibres of white and green mineral
polish = 0.6       # shine of the rubbed face
g1   = aniso_noise(scale=(2, 26), octaves=6, gain=0.62, seed=101)
g2   = aniso_noise(scale=(3, 240), octaves=2, gain=0.6, seed=102)
s    = broken_plates(size=0.3, smallest=0.03, stretch=2.6, angle=0, stray=0.06, tilt=1, amount=0.65, small=0.25, patchy=0.3, ragged=0.7, worn=0.1, scars=0, seed=103)
q    = tile_random(s.id, seed=104).value
fib  = (s.lip + 0.4 * (q - 0.5)).smoothstep(0.25, 0.55)
patch = colonies(size=0.13, levels=3, amount=0.4, stretch=4, direction="x", edge=0.8, texture="smooth", seed=105)
d    = fine_detail(size=0.02, specks=0.2, pits=0.15, seed=106)
rock = ramp(g1, [(0.25, "#3d4a48"), (0.5, "#54655f"), (0.75, "#6f7f74")]) * (0.7 + 0.35 * g2 + 0.3 * d.tone)
calc = mix("#b9c4b4", "#ece9df", g2)
on   = max(fib * 0.85, patch.mask * (q - 0.35).smoothstep(0, 0.2) * 0.8)
h    = 0.7 * s.height + 0.3 * g1 + 0.12 * g2
material(relief=0.025, tile_size=0.5, base=surface(albedo=mix(rock, calc, on), roughness=0.55 - 0.45 * polish * (1 - on) * g1.smoothstep(0.3, 0.6) + 0.1 * g2, height=h + 0.04 * on))
