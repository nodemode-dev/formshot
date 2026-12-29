# Lychee skin, 4 cm across: rosy leather divided into little shields, each raised to a blunt point, tan where it dries
dry = 0.35         # drying to brown
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
c    = worley(scale=9, jitter=0.75, bend=0.12, seed=5851)
b    = worley(scale=44, bend=0.4, seed=5852)
rel  = c.border.smoothstep(0.0, 0.42)
pt   = (1 - c.f1 * 1.7).clamp()
soft = fbm(freq=3, octaves=6, gain=0.6, seed=5853)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, cracks=0.2, seed=5854)
red  = ramp((0.45 * c.id + 0.55 * soft).clamp(), [(0.1, "#a82c3a"), (0.45, "#c9485a"), (0.8, "#dc7a78")])
col  = mix(red, "#a8704c", (soft.smoothstep(0.6 - 0.3 * dry, 0.85 - 0.3 * dry) * dry * 1.6).clamp())
col  = mix(mix(col, "#e0a898", (0.09 - c.border).smoothstep(0, 0.08) * 0.6), "#6b2a2a", pt.smoothstep(0.72, 0.95) * 0.7) * (0.7 + 0.5 * d.tone)
material(relief=0.05 * (0.5 + depth), tile_size=0.04, base=surface(albedo=col, roughness=0.55 + 0.12 * d.tone, height=0.4 * rel.pow(0.7) + 0.6 * pt.pow(1.3) + 0.07 * b.border.smoothstep(0, 0.4) + 0.03 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
