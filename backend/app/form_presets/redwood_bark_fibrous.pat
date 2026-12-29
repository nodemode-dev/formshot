# Coast redwood bark, 1.2 m across: soft spongy red-brown fibres in long deep furrows that fork, loose strings hanging over the hollows

strings = 0.6      # loose strings
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
warm = 0.5         # red in the brown
flow = vec2(fbm(freq=2, octaves=4, gain=0.5, seed=461) - 0.5, 0)
a    = warp(aniso_noise(scale=(9, 2), octaves=2, gain=0.4, seed=462), by=flow, amount=0.16)
b    = warp(aniso_noise(scale=(26, 3), octaves=3, gain=0.6, seed=463), by=flow, amount=0.16)
f    = warp(aniso_noise(scale=(190, 5), octaves=5, gain=0.75, seed=464), by=flow, amount=0.16)
hair = scratches(count=700, length=(0.08, 0.3), width=0.0018, angle=90, angle_spread=16, curve=0.5, profile="round", seed=465)
ridge = (1 - abs(a - 0.5) * 7).clamp()
h    = 1 - ridge.pow(1.6) * 0.9
d    = fine_detail(size=0.02, specks=0.3, pits=0.2, seed=466)
col  = mix(mix("#6a4a3a", "#7a3f28", warm), mix("#a98871", "#b5714f", warm), 0.55 * f + 0.45 * b) * (0.35 + 0.5 * h + 0.45 * d.tone)
col  = mix(col, "#c39a7c", hair * strings * 0.5)
material(relief=0.075 * (0.5 + depth), tile_size=1.2, base=surface(albedo=mix("#2c1812", col, h.smoothstep(0.05, 0.4)), roughness=0.95, height=0.72 * h + 0.2 * b + 0.14 * f + 0.07 * hair * strings), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
