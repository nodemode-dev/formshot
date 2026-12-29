# Popcorn salt crust, 40 cm across: white knobbly halite grown in cauliflower clusters over brown salt mud
grown = 0.55       # how far the salt has spread
c    = colonies(size=0.15, levels=3, amount=0.35 + 0.5 * grown, lobes=0.7, edge=0.4, grain=0.022, rim_width=0.02, seed=11)
a    = worley(scale=24, bend=0.3, seed=12)
b    = worley(scale=70, bend=0.3, seed=13)
q    = tile_random(a.id, seed=14).value
knob = (1 - a.f1 * a.f1).clamp() * (0.5 + 0.7 * q) + 0.3 * (1 - b.f1 * b.f1).clamp()
on   = c.mask
fluf = fbm(freq=110, octaves=4, gain=0.95, seed=15)
d    = fine_detail(size=0.02, specks=0.5, pits=0.5, seed=16)
crk  = fractures(mode="network", scale=11, width=0.004, wiggle=0.5, branches=0.4, seed=17).depth
mud  = palette(colors=[(0, "#7b6450"), (0.5, "#8f7660"), (1, "#69543f")], size=0.12, seed=18) * (0.5 + d.tone)
mud  = mix(mix(mud, "#4b3a2b", crk * 0.7), "#cfc5b8", (fluf - 0.6).smoothstep(0, 0.1) * 0.6)
salt = mix("#c9c0b4", "#efece6", (0.5 * knob + 0.6 * fluf).smoothstep(0.2, 0.9))
h    = 0.1 + 0.05 * d.height - 0.06 * crk
material(relief=0.045, tile_size=0.4, base=surface(albedo=mix(mud, salt, on), roughness=0.9 - 0.25 * on * q, height=h + on * (0.12 + 0.5 * c.interior * 0.4 + 0.55 * knob + 0.06 * fluf)))
