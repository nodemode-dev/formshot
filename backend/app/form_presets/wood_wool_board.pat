# Wood wool acoustic board, 30 cm across: long curled threads of spruce bound in pale cement, open tangled ceiling panel
cement= 0.25  # how much cement coats the threads
def threads(n, s1, wide):
    return scratches(count=n, bundle_size=3, bundle_width=0.018, fan=10, length=(0.12, 0.4), width=wide, width_var=0.4, angle_spread=360, curve=1, depth=(0.35, 1), profile="round", rough=0.3, seed=s1)
a    = threads(230, 3809, 0.013)
b    = threads(320, 7111, 0.0115)
c    = threads(420, 1653, 0.01)
top  = max(max(a, 0.8 * b), 0.6 * c)
tone = fbm(freq=14, octaves=5, gain=0.7, seed=6380)
d    = fine_detail(size=0.015, specks=0.4, pits=0.2, seed=5698)
hue  = (a - 0.8 * b).smoothstep(-0.3, 0.3)
wood = mix(mix("#b99a6c", "#dcc399", hue), "#a57f4e", tone.smoothstep(0.5, 0.75) * 0.6) * (0.6 + 0.7 * d.tone)
wood = mix(wood, "#c9c4b8", (cement * (0.5 + 0.7 * d.tint)).clamp())
material(relief=0.006, tile_size=0.3, base=surface(albedo=mix("#3d342a", wood, top.smoothstep(0.02, 0.45)), roughness=0.92, height=top))
