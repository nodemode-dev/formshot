# Fire agate, 6 cm across: brown bubbly chalcedony with coals inside: every bubble ringed in orange, gold and green flame

fire = 0.65        # strength of the flames
a = worley(scale=7, seed=2041)
b = worley(scale=15, seed=2042)
ra, rb = tile_random(a.id, seed=2043).value, tile_random(b.id, seed=2044).value
ha = (1 - (a.f1 / 0.85).pow(2)).clamp().pow(0.5) * (0.6 + 0.4 * ra)
hb = (1 - (b.f1 / 0.8).pow(2)).clamp().pow(0.5) * (0.35 + 0.35 * rb)
high = max(ha, hb + 0.12)
d = fine_detail(size=0.015, specks=0.2, pits=0.03, seed=2045)
flow = fbm(freq=6, octaves=5, gain=0.55, seed=2046)
t = fract(high * 2.6 + 0.35 * flow + 0.3 * ra)
flame = ramp(t, [(0, "#7a2c14"), (0.18, "#d9541f"), (0.36, "#f0a132"), (0.52, "#c9c93f"), (0.66, "#3f9d5a"), (0.8, "#5a4aa0"), (0.92, "#a83a3a"), (1, "#7a2c14")])
body = mix("#4a2415", "#8d5230", flow)
where = (high.smoothstep(0.35, 0.75) * (0.5 + 0.9 * flow)).clamp()
stone = mix(body, flame, fire * where) * (0.78 + 0.44 * d.tone)
material(relief=0.05, tile_size=0.06, base=surface(albedo=stone, roughness=0.07 + 0.05 * d.tone, height=0.15 + 0.8 * high + 0.02 * d.height, emissive=flame * fire * where * 0.08))
