# Bisque-fired clay, thrown, 14 cm across: unglazed pink-white pot wall with spiralling finger grooves, drag lines of grit, chalky and bare
groove = 0.5       # depth of the finger grooves
gloss = 0.5        # how glossy it is
@pixel(units=1, out="wall fine_")
def thrown(x, y):
    s = x
    v = (y * 8 + s * 1)
    f = v - floor(v)
    g = 0.5 + 0.5 * cos(6.2832 * (v + 0.1 * sin(6.2832 * v)))
    q = (y * 8 + s) * 9 + 1.2 * noise(x, y, 0.3, 0.06, 739)
    return g ** 0.7 + 0.12 * noise(x, y, 0.4, 0.08, 750), 0.5 + 0.5 * sin(6.2832 * q)
p    = thrown()
drag = scratches(count=130, length=(0.03, 0.2), width=0.0024, angle=-7, angle_spread=3, taper=0.9, seed=757)
grit = scatter(count=420, shape="chip", size=0.0036, scale=(0.3, 1), seed=766)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=774)
tint = warp(fbm(freq=3, octaves=4, gain=0.55, seed=785), amount=0.1, seed=792)
material(relief=0.006, tile_size=0.14, base=surface(albedo=mix(mix("#cf9f86", "#ecd8c6", 0.45 * tint + 0.3 * p.wall + 0.25 * fine), "#b98468", max(0.5 * drag, grit.height * 0.5)),
    roughness=((0.92) * (1.5 - gloss)).clamp(0.02, 1), height=p.wall * (0.4 + 0.8 * groove) + 0.05 * p.fine_ + 0.05 * fine - 0.1 * drag + 0.05 * grit.height))
