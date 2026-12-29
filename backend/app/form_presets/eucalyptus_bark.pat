# Eucalyptus bark, 80 cm across: smooth trunk shedding long strips, cream, salmon, grey and green underneath
shed = 0.5         # how much old bark has come away
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=2) - 0.5)
n1   = warp(aniso_noise(scale=(9, 3), octaves=5, gain=0.5, seed=3), by=flow, amount=0.1)
n2   = warp(aniso_noise(scale=(12, 3), octaves=5, gain=0.5, seed=4), by=flow, amount=0.1)
d    = fine_detail(size=0.02, specks=0.35, pits=0.25, seed=5)
line = aniso_noise(scale=(90, 8), octaves=4, gain=0.7, seed=6)
off_1 = (n1 - 0.62 + 0.24 * shed).smoothstep(0, 0.02)
off_2 = (n2 - 0.72 + 0.24 * shed).smoothstep(0, 0.02)
col  = mix("#8c8579", "#aaa294", 0.5 * d.tone + 0.5 * line)
col  = mix(col, mix("#c08e6d", "#d9b394", line), off_1)
col  = mix(col, mix("#a9b08d", "#dcd8bd", 0.5 * line + 0.5 * d.tone), off_2)
edge = max(off_1 * (1 - off_1), off_2 * (1 - off_2)) * 4
material(relief=0.014, tile_size=0.8, base=surface(albedo=mix(col, "#5d4636", edge * 0.7), roughness=0.62 + 0.12 * line, height=0.75 - 0.25 * off_1 - 0.2 * off_2 + 0.1 * line + 0.05 * d.height))
