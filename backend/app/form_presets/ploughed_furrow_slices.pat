# Ploughed furrow slices, 2.2 m across: heavy soil turned by the mouldboard in long overlapping slabs, shiny cut faces, broken edges, straw between
shine = 0.55       # polish left by the ploughshare
@pixel(units=7, out="h face id")
def turn(x, y):
    Y = y + 0.07 * noise(x, y, 2.5, 2.5, 191)
    n = floor(Y)
    f = Y - n
    m = n % 7
    c = x / 7 * 5 + rnd(m, 1, 192) * 5
    k = floor(c + 0.12 * noise(x, y, 0.6, 0.4, 193))
    g = abs(c - k - 0.5) * 2
    me = 1 + m * 5 + k % 5
    crest = 0.62 + 0.1 * (rnd(me, 1, 194) - 0.5) + 0.05 * noise(x, y, 0.5, 9, 195)
    up = smoothstep(f, 0, crest)
    h = up ** 0.8 * (0.8 + 0.3 * rnd(me, 2, 194)) if f < crest else 1 - smoothstep(f, crest, crest + 0.16) * 0.95
    if f >= crest:
        h *= 0.8 + 0.3 * rnd(me, 2, 194)
    split = smoothstep(g, 0.9, 1.0) * smoothstep(noise(x, y, 0.5, 0.5, 196), -0.3, 0.2)
    return h - 0.5 * split, smoothstep(f, 0.08, 0.2) * smoothstep(f, crest, crest - 0.1) * (1 - split), me
s    = turn()
r    = tile_random(s.id, seed=197).value
drag = aniso_noise(scale=(5, 170), octaves=4, gain=0.65, seed=198)
c    = rocks(density=1 - 0.75 * s.face, size=0.03, smallest=0.005, large=0.2, amount=0.9, chunky=0.7, rough=0.9, rounding=0.5, seed=199)
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.5, cracks=0.4, seed=200)
st   = scratches(density=1 - s.face, count=240, length=(0.02, 0.07), width=0.003, angle_spread=70, curve=0.3, profile="round", seed=201).smoothstep(0.3, 0.6)
soil = palette(id=s.id, colors=[(0, "#5a4231"), (0.5, "#6c513d"), (0.85, "#7d624c"), (1, "#4a3628")], size=0.12, seed=202) * (0.55 + 0.8 * d.tone) * (0.9 + 0.2 * r)
face = s.face * (0.5 + 0.5 * d.tint)
h    = 0.75 * s.h + 0.22 * c.height * (1 - s.face) + 0.05 * drag * s.face + 0.05 * d.height
material(relief=0.05, tile_size=2.2, base=surface(albedo=mix(soil, "#c0a674", st * 0.8), roughness=0.94 - 0.55 * shine * face, height=h + 0.03 * st))
