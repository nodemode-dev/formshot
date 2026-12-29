# Slot canyon wall, 4 m across: sandstone carved by floods into flowing waves, fine lines that swing with every curve, orange to violet
f = vec2(fbm(freq=2, octaves=2, gain=0.35, seed=251) - 0.5, fbm(freq=2, octaves=2, gain=0.35, seed=252) - 0.5)
carved = 0.6       # depth of the waves
w1   = warp(waves(shape="sine", freq=(1, 3)), by=f, amount=0.32)
w2   = warp(waves(shape="sine", freq=(-1, 7)), by=f, amount=0.26)
soft = fbm(freq=3, octaves=2, gain=0.35, seed=253)
h    = 0.6 * w1.pow(1.4) + 0.24 * w2.pow(1.3) + 0.3 * soft
@pixel(units=1, out="lam thin")
def layers(x, y):
    p = 9 * y + 2.6 * h
    a = 0.5 + 0.5 * noise(0.5, p / 9, 1, 0.05, 254)
    b = noise(0.5, p / 9, 1, 0.012, 255)
    return a, b
s    = layers()
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=256)
st   = ramp(s.lam, [(0.15, "#8d4636"), (0.35, "#bd6238"), (0.5, "#d98a4c"), (0.65, "#e9b27a"), (0.85, "#b8604a")])
shade = h.smoothstep(0.75, 0.15)
st   = mix(st * (0.8 + 0.2 * s.thin), "#6d4a63", shade * 0.5) * (0.72 + 0.5 * d.tone)
material(relief=0.16, tile_size=4, base=surface(albedo=st, roughness=0.88, height=(0.4 + carved) * h + 0.018 * s.thin + 0.006 * d.height))
