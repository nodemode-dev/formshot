# Hackberry bark, 40 cm across: smooth grey bark breaking out in tall corky warts and short walls, each built up in thin layers

warty = 0.55       # how much is covered
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h step")
def warts(x, y):
    a = fbm(x, y, 1.5, 2.6, 791, 3)
    b = 1 - 2.6 * abs(fbm(x, y, 1.9, 3.2, 792, 3))
    v = b + 0.7 * a - 0.75 + 0.9 * warty
    v += 0.1 * fbm(x, y, 0.3, 0.3, 793, 4)
    v = clamp(v, 0, 1)
    s = v * 7
    t = (floor(s) + smoothstep(s - floor(s), 0.0, 0.45)) / 7
    return t, s - floor(s)
w    = warts()
soft = fbm(freq=4, octaves=6, seed=794)
d    = fine_detail(size=0.03, specks=0.35, pits=0.4, cracks=0.3, seed=795)
flat = mix("#8c8c84", "#a9a89d", soft) * (0.65 + 0.6 * d.tone)
cork = mix(mix("#8b7a65", "#c0ad92", w.h), "#594838", (1 - w.step.smoothstep(0, 0.3)) * 0.6) * (0.5 + 0.8 * d.tone)
material(relief=0.055 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix(flat, cork, w.h.smoothstep(0.02, 0.15)), roughness=0.86, height=0.9 * w.h + 0.05 * soft + 0.04 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
