# Paper-cut layers, 40 cm across: sheets of card cut into rolling hills and stacked, dusk pink to deep teal, each throwing a shadow on the next
gap_ = 0.5         # shadow between the sheets
@pixel(units=8, out="height id edge_ near_")
def sheets(x, y):
    best, me, ed, nr = 0, 0, 0, 1
    p = y
    for k in range(4):
        j = floor(p) - 1 + k
        jj = j % 8
        c = 0.42 * sin(x * 0.7854 * (1 + floor(2.9 * rnd(jj, 1, 771))) + 6.28 * rnd(jj, 2, 772)) + 0.2 * sin(x * 0.7854 * (3 + floor(3 * rnd(jj, 3, 773))) + 6.28 * rnd(jj, 4, 774)) + 0.03 * noise(x, jj * 1.0, 0.4, 1, 775)
        d = y - j - c
        if d > 0:
            best, me, ed, nr = 0.25 + 0.1 * k - 0.1 * (p - floor(p)), 1 + jj, smoothstep(d, 0.035, 0.02), 9
        else:
            nr = min(nr, -d)
    return best, me, ed, nr
s    = sheets()
lay  = (s.id == 1) * 0.0 + tile_random(s.id, seed=776).value
card = fbm(freq=70, octaves=5, gain=0.8, seed=777)
fib  = scratches(count=700, length=(0.01, 0.04), width=0.0012, angle_spread=360, curve=0.6, seed=778)
@pixel(units=1, out="color")
def hue(x, y):
    k = s.id
    c = "#f3cdb0"
    if k == 2:
        c = "#eba692"
    if k == 3:
        c = "#cf7f8c"
    if k == 4:
        c = "#96688f"
    if k == 5:
        c = "#5b5f90"
    if k == 6:
        c = "#3b6f8e"
    if k == 7:
        c = "#5f9c9c"
    if k == 8:
        c = "#b4cbae"
    return c
col  = hue().color
shade = s.near_.smoothstep(0.0, 0.32)
material(relief=0.03, tile_size=0.4, base=surface(albedo=mix(col * (0.88 + 0.18 * card) * (1 - (0.55 * gap_) * (1 - shade)), "#f0ebe2", s.edge_ * 0.6 + 0.12 * fib), roughness=0.86 + 0.08 * card, height=2.2 * s.height + 0.02 * card - 0 * lay))
