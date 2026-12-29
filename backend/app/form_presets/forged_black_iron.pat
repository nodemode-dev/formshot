# Forged black iron, 25 cm across: flats left by the hammer, blue-black fire scale flaked off in places, edges burnished to grey
flaked = 0.35      # scale that has come off
w    = worley(scale=6, bend=0.25, stretch=2, along="x", seed=652)
r, s = tile_random(w.id, seed=659).value, tile_random(w.id, seed=666).value
v    = worley(scale=9, bend=0.25, seed=673)
face = 0.6 * w.f1 + 0.35 * v.f1 + 0.25 * r
k    = peel_off(height=face, amount=0.05 + 0.6 * flaked, size=0.025, rough=0.75, seed=680)
d    = fine_detail(size=0.02, specks=0.3, pits=0.35, seed=687)
rub  = (face + 0.2 * d.tone - 0.95).smoothstep(0, 0.2)
bare = max(k.gone, rub).threshold(0.55)
black = mix(mix("#33363b", "#4b5058", d.tone), "#4d4640", s * 0.4)
material(relief=0.04, tile_size=0.25, base=surface(albedo=mix(black, mix("#83868a", "#a9abad", d.tone), bare), metallic=bare, roughness=mix(0.4 + 0.2 * d.tone, 0.4 + 0.12 * d.tone, bare), height=0.7 * face - 0.03 * k.gone + 0.05 * d.height))
