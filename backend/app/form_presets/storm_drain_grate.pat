# Storm drain grate, 1.2 m across: square cast iron gully gratings with bars and a rounded frame set in wet asphalt, bright worn edges
rust = 0.4         # rust
worn = 0.5         # polish by wheels
@pixel(units=12, out="iron e hole")
def lay(x, y):
    px, py = x - 6, y - 6
    b = box(px, py, 4.0, 4.0, 0.35)
    if b > 0:
        return 0, b, 0
    inn = box(px, py, 3.35, 3.35, 0.15)
    if inn > -0.10 and inn < 0.02:
        return 1, 0, 0.8
    if inn >= 0.02:
        return 1, 1, 0
    col = abs(px) < 0.28
    i = floor((py + 3.25) / 0.8125)
    f = (py + 3.25) / 0.8125 - i - 0.5
    q = abs(px) - 1.75
    s = max(abs(q) - 1.22, 0)
    slot = hypot(s, f * 0.8125) - 0.22
    if i < 0 or i > 7:
        slot = 1
    return 1, min(slot, 1), smoothstep(slot, 0.03, -0.03)
w    = lay()
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=2011)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=2012)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.008, smallest=0.002, amount=1, large=0.4, proud=1, rough=0.8, expose=0.35 + 0.65 * raw, seed=2013)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=2014)
rock = ramp(tile_random(a.id, seed=2015).value, [(0, "#4b4a48"), (0.333, "#6b6863"), (0.667, "#89847b"), (1, "#575552")])
wall = mix("#2a2928", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
fg   = fbm(freq=80, octaves=6, gain=0.85, seed=2017)
r    = (0.6 * soft + 0.45 * fg - 0.68 + 0.5 * rust - 0.15 * worn).smoothstep(0, 0.15)
edge = w.e.smoothstep(0.16, 0.03) * w.iron
brt  = (worn * (0.5 * edge + 0.9 * soft) - 0.35).smoothstep(0, 0.1) * (1 - r)
iron = mix(mix("#434548" * (0.7 + 0.6 * fg), ramp(fg, ["#54301f", "#82492a", "#a56c42"]), r), "#9a9b9b", 0.75 * brt)
wall = mix(mix(wall, iron, w.iron), "#1e1d1c", w.hole)
sill = (1 - w.iron) * w.e.smoothstep(0.35, 0.05)
wall = mix(wall, "#3a332b", 0.6 * sill)
material(relief=0.035, tile_size=1.2, base=surface(albedo=wall, roughness=mix(0.8, 0.55 + 0.3 * r - 0.2 * brt, w.iron), height=mix(0.62 + 0.25 * (a.height - 0.6) - 0.1 * sill, 0.70 + 0.05 * fg - 0.75 * w.hole, w.iron)))
