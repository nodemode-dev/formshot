# Hornbeam bark, 70 cm across: steel-grey trunk with long muscles and hollows under the skin, a net of silver lines stretched over them

muscle = 0.6       # how strongly the trunk is fluted
rain = 0.08        # wet after rain
flow = vec2(fbm(freq=2, octaves=3, gain=0.5, seed=521) - 0.5, 0)
f    = warp(aniso_noise(scale=(5, 1), octaves=2, gain=0.35, seed=522), by=flow, amount=0.25)
net  = worley(scale=16, stretch=4, along="y", bend=0.35, seed=523)
line = warp((0.16 - net.border).smoothstep(0, 0.13), by=flow, amount=0.25)
fib  = aniso_noise(scale=(100, 10), octaves=4, gain=0.7, seed=524)
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, cracks=0.1, seed=525)
h    = f.smoothstep(0.2, 0.8)
skin = mix("#5e625e", "#8a8d86", 0.6 * h + 0.4 * fib) * (0.62 + 0.65 * d.tone)
col  = mix(skin, "#c4c6bd", line * (0.45 + 0.4 * fib))
algae = fbm(freq=4, octaves=7, gain=0.66, seed=526).smoothstep(0.58, 0.74) * (1 - h)
material(relief=0.02 + 0.06 * muscle, tile_size=0.7, base=surface(albedo=mix(col, "#66774a", algae * 0.6), roughness=0.66 + 0.12 * d.tone, height=0.92 * h + 0.03 * line + 0.02 * fib + 0.015 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
