# Pebble mosaic rosette, 1.6 m across: black and white river pebbles set on edge in a four-leaved flower inside a dark ring, Mediterranean courtyard
polish = 0.5       # polish of the pebbles
grime = 0.3        # dirt and algae
@pixel(units=2, out="e id dark")
def lay(x, y):
    ci, cj = floor(x), floor(y)
    px, py = x - ci - 0.5, y - cj - 0.5
    r = hypot(px, py)
    a = atan2(py, px)
    if r < 0.475:
        q = r / 0.0475
        k = floor(q)
        n = max(3, round(6.2831853 * (k + 0.5) / 1.9))
        t = (a / 6.2831853 + 0.5) * n + 0.37 * k + 0.12 * noise(x, y, 0.1, 0.1, 3)
        c = floor(t)
        u, v = (t - c - 0.5) * 1.9 , (q - k - 0.5)
        wh = 1 + c % n + 60 * k + 1000 * (ci + 2 * cj)
        e = 0.50 * (0.90 + 0.14 * rnd(wh, 1, 5)) - hypot(u * 0.54, v)
        cr = (k + 0.5) * 0.0475
        ca = ((c + 0.5 - 0.37 * k) / n - 0.5) * 6.2831853
        pet = 0.40 * abs(cos(2 * ca)) ** 0.7
        dark = max((cr < pet) * (cr > 0.04), (k == 9) + (k == 0))
        return e, wh, dark
    g = 20
    i, j = floor(x * g), floor(y * g)
    ii, jj = i % 40, j % 40
    wh = 9000 + ii + 40 * jj
    e = 0.50 * (0.85 + 0.2 * rnd(ii, jj, 7)) - hypot(x * g - i - 0.5 + 0.2 * (rnd(ii, jj, 8) - 0.5), (y * g - j - 0.5) * 1.1)
    return min(e, (r - 0.475) * 18), wh, (i + j) % 4 < 1
w    = lay()
own  = tile_random(w.id, seed=1841).value
d    = fine_detail(id=w.id, size=0.03, specks=0.35, pits=0.15, seed=1842)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1843)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1844)
on   = w.e.smoothstep(0.0, 0.03)
bump = w.e.smoothstep(0.0, 0.33).pow(0.55)
blk  = ramp(own, [(0, "#2f3236"), (0.333, "#474a4e"), (0.667, "#3a3a3c"), (1, "#585652")])
wht  = ramp(own, [(0, "#d9d4c8"), (0.333, "#e9e5da"), (0.667, "#cdc6b6"), (1, "#e6dccb")])
rock = mix(wht, blk, w.dark) * (0.55 + 0.9 * d.tone)
bed  = mix("#857a68", "#aa9e8a", d.tint) * (0.45 + 0.9 * fuzz)
wall = mix(bed, rock, on)
wall = mix(wall, "#5d5a45", grime * soft.smoothstep(0.45, 0.75) * 0.6)
hh   = mix(0.18 + 0.1 * fuzz, 0.25 + 0.6 * bump + 0.12 * own, on)
rgh  = mix(0.95, 0.75 - 0.45 * polish, on)
material(relief=0.008, tile_size=1.6, base=surface(albedo=wall, roughness=rgh, height=hh))
