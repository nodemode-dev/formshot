# Clouded leopard fur, 50 cm across: huge cloud blotches with black trailing rims, dusky inside, thin tawny lanes between
rims = 0.9         # blackness of the rims
@pixel(units=4, out="cloud rim shade")
def clouds(x, y):
    a, b = x + 0.2 * fbm(x, y, 0.7, 0.7, 91, 4), y + 0.2 * fbm(x, y, 0.7, 0.7, 92, 4)
    d, who = cells(a, b, 0.95, 93)
    d2, w2 = cells(a - 0.07, b - 0.09, 0.95, 93)
    inn = smoothstep(d, 0.05, 0.085)
    trail = smoothstep(d2, 0.17, 0.09) * inn
    return inn, max(trail * (w2 == who), smoothstep(abs(d - 0.075), 0.035, 0.015)), smoothstep(d2, 0.1, 0.45)
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=101) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=102) - 0.5))
hair = warp(aniso_noise(scale=(170, 11), octaves=3, gain=0.75, seed=103), by=flow, amount=0.08)
tuft = warp(aniso_noise(scale=(34, 7), octaves=3, gain=0.6, seed=104), by=flow, amount=0.08)

c    = clouds()
cl   = warp(c.cloud, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.03)
rim  = warp(c.rim, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.03)
dots = scatter(count=70, size=0.014, scale=(0.4, 1), outline="natural", softness=0.2, seed=105).height * c.shade.smoothstep(0.2, 0.5)
lane = mix("#dcc193", "#c29d63", tuft)
dusk = mix("#7d6a4e", "#b79a6c", c.shade)
col  = mix(lane, dusk, cl) * (0.6 + 0.75 * hair)
col  = mix(col, mix("#282422", "#4b423b", hair), max(rim, 0.8 * dots) * rims)
material(relief=0.016, tile_size=0.5, base=surface(albedo=col, roughness=0.72 + 0.1 * tuft, height=0.5 * hair + 0.45 * tuft))
