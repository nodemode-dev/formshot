# Chinese garden pebble paving, 1.4 m across: thin grey tiles set on edge draw a net of linked eight-cornered fields filled with cream, rust and black pebbles
polish = 0.5       # polish of the pebbles
grime = 0.3        # dirt and algae
@pixel(units=32, out="e id dark tile")
def lay(x, y):
    px, py = (x + 0.0) % 8 - 4, y % 8 - 4
    ax, ay = abs(px), abs(py)
    o = max(max(ax, ay), (ax + ay) * 0.7071)
    ln = abs(o - 3.62)
    ln = min(ln, max(4 - ax, 0) + 9 * (ay > 1.5)) if ay < 1.5 else ln
    ln = min(ln, max(4 - ay, 0) + 9 * (ax > 1.5)) if ax < 1.5 else ln
    inn = abs(max(ax, ay) - 1.35)
    ln = min(ln, inn)
    fld = (o < 3.62) + (max(ax, ay) < 1.35)
    if ln < 0.16:
        s = x + y if abs(ax - ay) < 1.6 and o > 3 else (x if ay > ax else y)
        q = floor(s / 2)
        return 0.40 * smoothstep(0.16 - ln, 0, 0.05), 20000 + q % 60 + 60 * fld, 0, 1
    d, who = cells(x * 1.0, y, 0.72, 5)
    e = min(d, (ln - 0.16)) * 1.4
    return e, 1 + floor(who * 9000), fld, 0
w    = lay()
own  = tile_random(w.id, seed=1851).value
d    = fine_detail(id=w.id, size=0.03, specks=0.35, pits=0.15, seed=1852)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1853)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=1854)
on   = w.e.smoothstep(0.0, 0.03)
bump = w.e.smoothstep(0.0, 0.33).pow(0.55)
blk  = ramp(own, [(0, "#37393c"), (0.5, "#4c4d4e"), (1, "#5b5852")])
wht  = ramp(own, [(0, "#cbbfa5"), (0.333, "#ddd3bd"), (0.667, "#b9a98b"), (1, "#e2dbc9")])
rock = mix(wht, blk, (w.dark == 2).clamp()) * (0.55 + 0.9 * d.tone)
bed  = mix("#857a68", "#aa9e8a", d.tint) * (0.45 + 0.9 * fuzz)
wall = mix(bed, rock, on)
wall = mix(wall, "#5d5a45", grime * soft.smoothstep(0.45, 0.75) * 0.6)
hh   = mix(0.18 + 0.1 * fuzz, 0.25 + 0.6 * bump + 0.12 * own, on)
rgh  = mix(0.95, 0.75 - 0.45 * polish, on)
rust = ramp(own, ["#8e5a42", "#a97559", "#77493a", "#b98a6c"]) * (0.55 + 0.9 * d.tone)
wall = mix(wall, rust, on * (w.dark == 0).clamp() * (1 - w.tile))
wall = mix(wall, "#5a5f64" * (0.6 + 0.4 * own + 0.4 * d.tone), w.tile * on)
material(relief=0.014, tile_size=1.4, base=surface(albedo=wall, roughness=rgh, height=mix(hh, 0.92 * on + 0.05 * own, w.tile)))
