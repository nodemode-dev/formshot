# Harrowed seedbed, 1.6 m across: fine crumbly earth combed by harrow tines in weaving lines, wheel marks pressed across, a few flints
tines = 0.55       # depth of the tine lines
@pixel(units=1, out="comb wheel")
def comb_(x, y):
    p = x + 0.02 * sin(6.28318 * (2 * y)) + 0.006 * noise(x, y, 0.2, 0.2, 341)
    f = p * 26
    k = floor(f)
    g = abs(f - k - 0.5) * 2
    d = 0.5 + 0.5 * rnd(k % 26, 1, 342)
    c = y + 0.02 * noise(x, 0.5, 0.5, 1, 343)
    e = min(abs(c - 0.3), abs(c - 0.78))
    v = x * 24 + 3 * abs(e) * 12
    lug = smoothstep(abs(v - floor(v) - 0.5), 0.14, 0.26)
    wh = smoothstep(e, 0.075, 0.062)
    return smoothstep(g, 0.0, 0.9) * d + (1 - d), wh * (0.45 + 0.55 * lug)
t    = comb_()
damp = fbm(freq=4, octaves=7, gain=0.63, seed=344)
c    = rocks(density=(0.4 + 0.6 * t.comb) * (1 - 0.8 * t.wheel), size=0.02, smallest=0.0035, large=0.2, amount=1, patchy=0.3, chunky=0.75, rough=0.9, rounding=0.6, seed=345)
r    = tile_random(c.id, seed=346).value
s    = rocks(density=0.05, size=0.018, smallest=0.007, large=0.4, amount=0.4, chunky=0.7, rough=0.3, seed=347)
d    = fine_detail(size=0.02, specks=0.4, pits=0.5, seed=348)
on   = 1 - s.ground
soil = palette(id=c.id, colors=[(0, "#75593f"), (0.5, "#896b4e"), (0.8, "#9b7c5d"), (1, "#634a34")], size=0.1, seed=349) * (0.55 + 0.85 * d.tone) * (0.85 + 0.25 * r)
soil = soil * (1.12 - 0.3 * damp - 0.18 * t.wheel - 0.2 * (1 - t.comb))
h    = 0.5 + (0.2 + 0.5 * tines) * 0.7 * t.comb * (1 - t.wheel) - 0.3 * t.wheel + 0.32 * c.height + 0.04 * d.height
material(relief=0.034, tile_size=1.6, base=surface(albedo=mix(soil, mix("#a79f92", "#5f5c5a", tile_random(s.id, seed=350).value) * (0.6 + 0.7 * d.tone), on), roughness=0.95 - 0.2 * t.wheel, height=h + 0.35 * s.height * on))
