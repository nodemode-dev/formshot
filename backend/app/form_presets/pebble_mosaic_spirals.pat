# Pebble spiral mosaic, 1.6 m across: running-dog scrolls of dark pebbles curling into each other on a pale pebble ground, Greek island threshold
polish = 0.5       # polish of the pebbles
grime = 0.3        # dirt and algae
@pixel(units=36, out="e id dark")
def lay(x, y):
    d, who = cells(x, y, 0.62, 4)
    j = floor(y / 9)
    s = 1 - 2 * (j % 2)
    v = y - 9 * j - 4.5
    b = abs(v)
    i = floor(x / 9)
    px = (x - 9 * i - 4.5) * s
    r = hypot(px, v)
    a = atan2(v, px) / 6.2831853
    q = r / 1.30 - a
    band = abs(q - round(q)) * 1.30
    dark = (band < 0.36 and r < 3.4 and r > 0.0) or (abs(b - 4.15) < 0.36) or r < 0.5
    dark = dark or (abs(v - 3.0 * (px / 4.5) ** 3 * 1.0) < 0.40 and r > 3.2)
    return d * 1.5, 1 + floor(who * 9000), dark
w    = lay()
own  = tile_random(w.id, seed=1861).value
d    = fine_detail(id=w.id, size=0.03, specks=0.35, pits=0.15, seed=1862)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1863)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1864)
on   = w.e.smoothstep(0.0, 0.03)
bump = w.e.smoothstep(0.0, 0.33).pow(0.55)
blk  = ramp(own, [(0, "#2e3440"), (0.333, "#434a56"), (0.667, "#383c44"), (1, "#585e68")])
wht  = ramp(own, [(0, "#d8cfbb"), (0.333, "#e6dfd0"), (0.667, "#c4b89f"), (1, "#cfc0a4")])
rock = mix(wht, blk, w.dark) * (0.55 + 0.9 * d.tone)
bed  = mix("#857a68", "#aa9e8a", d.tint) * (0.45 + 0.9 * fuzz)
wall = mix(bed, rock, on)
wall = mix(wall, "#5d5a45", grime * soft.smoothstep(0.45, 0.75) * 0.6)
hh   = mix(0.18 + 0.1 * fuzz, 0.25 + 0.6 * bump + 0.12 * own, on)
rgh  = mix(0.95, 0.75 - 0.45 * polish, on)
material(relief=0.013, tile_size=1.6, base=surface(albedo=wall, roughness=rgh, height=hh))
