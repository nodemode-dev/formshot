# Forest litter of twigs, 80 cm across: dry sticks, bark flakes and cone scales fallen on dark humus in a deep loose mesh
dense = 0.5        # how thick the twigs lie
soft = fbm(freq=5, octaves=6, gain=0.6, seed=331)
a    = debris(ground=soft * 0.4, size=0.3, smallest=0.04, wide=0.034, amount=0.35 + 0.9 * dense, small=0.8, split=0.04, chips=0.05, bend=0.9, torn=0.7, patchy=0.4, seed=332)
b    = debris(size=0.05, smallest=0.012, wide=0.3, amount=0.9, small=0.5, split=0.9, chips=0.9, bend=0.3, torn=0.4, patchy=0.5, seed=333)
r, q = tile_random(a.id, seed=334).value, tile_random(b.id, seed=335).value
d    = fine_detail(size=0.02, specks=0.6, pits=0.4, seed=336)
hum  = palette(colors=[(0, "#33271d"), (0.6, "#463527"), (1, "#574330")], size=0.05, speckle=0.7, seed=337) * (0.5 + d.tone)
bark = ramp(q, ["#5a4230", "#7a5a40", "#8f7354", "#463729"]) * (0.6 + 0.7 * b.grain)
lich = (fbm(freq=30, octaves=5, gain=0.7, seed=338) - 0.6).smoothstep(0, 0.05) * r.smoothstep(0.5, 0.7)
twig = mix(ramp(r, ["#6d5c4c", "#93826d", "#584638", "#a5957f"]) * (0.5 + 0.8 * a.grain), "#a3ad8e", lich * 0.8)
low  = 0.2 * soft + 0.05 * d.height
mid  = mix(low, low + 0.08 + 0.12 * b.height, b.cover)
material(relief=0.06, tile_size=0.8, base=surface(albedo=mix(mix(hum, bark, b.cover), twig, a.cover), roughness=0.9 - 0.12 * a.cover, height=mix(mid, 0.28 + 0.75 * a.height, a.cover)))
