# Elder bark, 25 cm across: soft corky ribs in short crooked lengths, buff and grey, meeting and breaking off over darker hollows

moss = 0.35        # moss in the hollows
rain = 0.08        # wet after rain
@pixel(units=9, out="h s")
def ribs(x, y):
    px = x + 0.5 * fbm(x, y, 1.6, 2.2, 531, 4)
    v = 0
    for k in range(3):
        q = px * (1 + k * 0.0) + k * 0.33 + 0.6 * fbm(x, y, 2.2, 3.4, 532 + 7 * k, 2)
        ridge = 1 - abs(2 * (q - floor(q)) - 1)
        on = smoothstep(noise(x, y, 0.8, 1.9, 533 + 5 * k), -0.25, 0.25)
        v = max(v, ridge * on * (0.7 + 0.3 * k * 0.5))
    return v, v
r    = ribs()
cr   = fractures(scale=12, width=0.005, wiggle=0.8, branches=0.7, detail=36, rough=0.8, seed=534)
d    = fine_detail(size=0.04, specks=0.4, pits=0.6, cracks=0.5, seed=535)
h    = (r.h + 0.35 * (d.height - 0.5)).clamp().smoothstep(0.15, 0.85) - 0.2 * cr.depth
cork = palette(colors=[(0, "#a8987c"), (0.45, "#c0b194"), (0.8, "#8d7f68"), (1, "#a39f8d")], size=0.07, seed=536) * (0.4 + 0.3 * h + 0.65 * d.tone)
low  = mix("#4b3f30", mix("#4f5f2a", "#7f8c42", d.tint), (fbm(freq=6, octaves=6, gain=0.65, seed=537).smoothstep(0.7 - 0.45 * moss, 0.75)))
material(relief=0.055, tile_size=0.25, base=surface(albedo=mix(low * (0.5 + 0.7 * d.tone), cork, h.smoothstep(0.08, 0.4)), roughness=0.94, height=h + 0.1 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
