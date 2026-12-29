# Yew bark, 35 cm across: long thin scales of plum, purple and chestnut flaking from an old fluted trunk, blood-red where fresh

red  = 0.5         # fresh red places
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
flow = vec2(fbm(freq=2, octaves=3, gain=0.5, seed=561) - 0.5, 0)
a    = broken_plates(size=0.14, smallest=0.015, stretch=3.5, angle=0, stray=0.12, tilt=0.8, amount=1, small=0.7, patchy=0.5, ragged=0.6, worn=0.2, scars=0.5, seed=562)
f    = warp(aniso_noise(scale=(5, 1), octaves=2, seed=563), by=flow, amount=0.2)
r    = tile_random(a.id, seed=564).value
fib  = aniso_noise(scale=(150, 10), octaves=4, gain=0.72, seed=565)
d    = fine_detail(id=a.id, size=0.03, specks=0.3, pits=0.15, cracks=0.3, seed=566)
col  = ramp(0.75 * r + 0.25 * fib, [(0, "#4a3a3c"), (0.3, "#66504c"), (0.55, "#8a7060"), (0.8, "#6b5460"), (1, "#a89684")])
col  = mix(col, mix("#8a3a2c", "#aa5c44", d.tint), (a.scar * red + (0.12 * red - r).smoothstep(0, 0.02)).clamp()) * (0.45 + 0.35 * f + 0.65 * d.tone)
material(relief=0.03 * (0.5 + depth), tile_size=0.35, base=surface(albedo=mix(col, "#2e1a1a", a.gap * 0.7), roughness=0.74 + 0.1 * fib, height=0.55 * f + 0.4 * a.height + 0.05 * fib + 0.03 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
