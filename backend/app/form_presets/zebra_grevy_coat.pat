# Grevy's zebra coat, 60 cm across: many narrow pinstripes closing into chevrons along the haunch
black = 0.9        # depth of the stripes
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=391) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=392) - 0.5))
hair = warp(aniso_noise(scale=(240, 28), octaves=3, gain=0.75, seed=393), by=flow, amount=0.03)
tuft = warp(aniso_noise(scale=(48, 18), octaves=3, gain=0.6, seed=394), by=flow, amount=0.03)

@pixel(units=1, out="line")
def pins(x, y):
    a = 0.5 - abs(x - 0.5)
    k = smoothstep(a, 0.0, 0.4)
    v = y * 14 + 4.0 * k * (1 - 0.0 * k) + 0.7 * noise(x, y, 0.35, 0.35, 395) + 0.25 * noise(x, y, 0.1, 0.1, 396)
    f = abs(v - floor(v) - 0.5) * 2
    return smoothstep(f, 0.42, 0.56)
line = warp(pins(), by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.01)
soft = fbm(freq=3, octaves=5, gain=0.55, seed=397)
white = mix("#d6cdbb", "#efeade", 0.5 * tuft + 0.5 * soft)
col  = mix(white, mix("#2b2726", "#4d4541", hair), line * black) * (0.75 + 0.35 * hair)
material(relief=0.005, tile_size=0.6, base=surface(albedo=col, roughness=0.66 + 0.1 * tuft, height=0.5 * hair + 0.35 * tuft))
