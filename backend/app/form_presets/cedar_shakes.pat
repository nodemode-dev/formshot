# Split cedar shakes, 1.6 m across: rough butts at uneven lengths, deep grooves along the split, red heartwood under the grey
weathered = 0.55   # how far the red has turned grey
@pixel(units=8, out="height id uv butt")
def shakes(x, y):
    best, me, uu, vv, lip = -9, 0, 0, 0, 0
    for k in range(3):
        j = floor(y) + k - 1
        jj = (j + 8) % 8
        u = x * 1.5 + 12 * rnd(jj, 1, 2)
        i = floor(u)
        w0, w1 = 0.38 * (rnd(i % 12, jj, 3) - 0.5), 0.38 * (rnd((i + 1) % 12, jj, 3) - 0.5)
        if u - i < w0:
            i -= 1
            w0, w1 = 0.38 * (rnd((i + 12) % 12, jj, 3) - 0.5), w0
        elif u - i - 1 > w1:
            i += 1
            w0, w1 = w1, 0.38 * (rnd((i + 1) % 12, jj, 3) - 0.5)
        ii = (i + 12) % 12
        a = (u - i - w0) / (1 + w1 - w0)
        end = j + 1 + 0.16 * (rnd(ii, jj, 4) - 0.5) + 0.03 * fbm(x, y, 0.2, 0.2, 5)
        d = end - y
        if d > 0 and d < 2 and min(a, 1 - a) > 0.018:
            h = 1 - 0.42 * d + 0.1 * rnd(ii, jj, 6)
            if h > best:
                best, me, uu, vv, lip = h, 1 + ii + 12 * jj, a, clamp(1 - d / 2, 0, 1), d
    return max(best, 0), me, (vv, uu), smoothstep(lip, 0.07, 0.0)
s    = shakes()
long = aniso_noise(scale=(150, 5), octaves=5, gain=0.75, seed=2)
rip  = aniso_noise(scale=(46, 2), octaves=3, gain=0.6, seed=6)
grain = (0.6 * long + 0.5 * rip).auto_levels()
r, q = tile_random(s.id, seed=3).value, tile_random(s.id, seed=4).value
red  = ramp(grain, [(0, "#5c2f1d"), (0.5, "#8d5233"), (1, "#b47a50")])
grey = ramp(grain, [(0, "#4b453f"), (0.5, "#7d746a"), (1, "#a69c90")])
wood = mix(red, grey, (weathered + 0.7 * (r - 0.5)).clamp()) * (0.78 + 0.4 * q)
dark = (0.25 - s.height).smoothstep(0, 0.25)
material(relief=0.03, tile_size=1.6, base=surface(albedo=mix(mix(wood, "#34251b", s.butt * 0.55), "#120d0a", dark), roughness=0.88, height=0.8 * s.height + 0.17 * grain))
