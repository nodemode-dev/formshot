# Strangler fig, 1.2 m across: smooth pale roots that have flowed together into a living net round their host tree, dark hollows between

fused = 0.5        # how far the roots have closed up
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h low")
def flowing(x, y):
    tot, top = 0, 0
    for g in range(4):
        lean = 1 if g < 2 else -1
        px = x + 0.9 * noise(x, y, 2.6, 3, 721 + g) + 0.3 * noise(x, y, 1, 1.3, 731 + g) + 0.27 * g
        q = px * (0.6667 if g % 2 == 0 else 1) + lean * y * (0.3333 if g % 2 == 0 else 0.16667 * (1 if g < 2 else 2))
        if g == 0:
            q = px * 0.6667
        i = floor(q)
        w = (0.15 + 0.1 * fused) * (1 + 0.45 * noise(x, y, 1.7, 2.4, 741 + g)) * (1.3 if g == 0 else 0.85)
        c = (q - i - 0.5) / w
        r = exp(-c * c * 1.6) * (1 if g == 0 else 0.8)
        tot += r * r * r
        top = max(top, r)
    h = tot ** 0.3333
    return min(h, 1.25) / 1.25, top
a    = flowing()
root = (a.h + 0.03 * (fbm(freq=20, octaves=4, seed=751) - 0.5)).smoothstep(0.24, 0.34)
wr   = warp(aniso_noise(scale=(8, 120), octaves=4, gain=0.65, seed=725), amount=0.05, freq=4, seed=726)
d    = fine_detail(size=0.02, specks=0.3, pits=0.25, cracks=0.2, seed=727)
soft = fbm(freq=5, octaves=6, seed=728)
skin = mix(mix("#8f8674", "#b8ad98", soft), "#8a9170", fbm(freq=6, octaves=6, seed=729).smoothstep(0.55, 0.72) * 0.6) * (0.5 + 0.4 * a.h + 0.4 * d.tone + 0.12 * wr)
host = worley(scale=14, stretch=2, bend=0.8, seed=730).border.smoothstep(0, 0.3)
back = mix("#241f18", "#4b4032", host) * (0.6 + 0.6 * d.tone)
material(relief=0.1 * (0.5 + depth), tile_size=1.2, base=surface(albedo=mix(back, skin, root), roughness=mix(0.95, 0.66, root), height=max(0.14 * host, a.h) + 0.015 * wr + 0.01 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
