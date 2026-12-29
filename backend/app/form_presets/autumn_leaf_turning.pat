# Autumn leaf up close, 6 cm across: a maple leaf on the turn under a lens: green still held along the netted veins, yellow and scarlet in the cells between

turned = 0.55      # how far autumn has come
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
n0   = worley(scale=3, bend=0.12, seed=2871)
n1   = worley(scale=9, bend=0.25, seed=2872)
n2   = worley(scale=26, bend=0.5, seed=2873)
n3   = worley(scale=70, bend=0.5, seed=2874)
v0   = (0.055 - n0.border).smoothstep(0, 0.045)
v1   = (0.07 - n1.border).smoothstep(0, 0.06)
v2   = (0.08 - n2.border).smoothstep(0, 0.06)
v3   = (0.1 - n3.border).smoothstep(0, 0.08)
line = max(max(v0, 0.75 * v1), max(0.45 * v2, 0.25 * v3))
soft = fbm(freq=3, octaves=6, gain=0.6, seed=2875)
d    = fine_detail(size=0.02, specks=0.4, pits=0.2, seed=2876)
near = min(n0.border * 2.6, n1.border * 1.5)
t    = (1.5 * near + 1.0 * (soft - 0.5) + 0.22 * (n2.id - 0.5) + 1.2 * (turned - 0.5) - 0.1).clamp()
col  = ramp(t, [(0, "#3f7030"), (0.25, "#8a9a35"), (0.42, "#dcae34"), (0.62, "#dd7a26"), (0.8, "#c0392a"), (1, "#97262c")]) * (0.75 + 0.45 * d.tone)
spot = scatter(count=50, shape="disc", size=0.02, scale=(0.15, 1), rough=0.9, outline="natural", seed=2877)
col  = mix(col, "#4a2a1c", spot.height.smoothstep(0.1, 0.5) * 0.8)
material(relief=0.028 * (0.5 + depth), tile_size=0.06, base=surface(albedo=mix(col, "#e8d08e", line * 0.8), roughness=0.5 + 0.15 * d.tone, height=0.35 + 0.35 * near.smoothstep(0, 0.4) + 0.08 * n2.border.smoothstep(0, 0.4) + 0.4 * v0 + 0.15 * v1 - 0.05 * v2 + 0.03 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
