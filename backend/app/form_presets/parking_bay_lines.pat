# Parking bay markings, 7.5 m across: white bay lines on a dark car park, a T at each end, oil drips in the middle of the bays, tyre marks on the paint
wear = 0.4         # how much paint the wheels have taken
g    = aggregate(size=0.0045, smallest=0.0015, amount=0.9, proud=0.7, seed=384)
@pixel(units=6, out="line_ bay")
def form(x, y):
    a = x - 3 * floor(x / 3) - 1.5
    b = y - 3
    r = 0.012 * fbm(x, y, 0.08, 0.08, 391, 3)
    d = max(abs(a) - 0.055, abs(b) - 2.2)
    t = max(abs(a) - 0.42, abs(abs(b) - 2.2) - 0.055)
    m = max(abs(abs(a) - 1.5) - 0.9, abs(abs(b) - 1.1) - 0.8)
    o = 1 - hypot((abs(a) - 1.5) / 0.55, (abs(b) - 1.2) / 0.7)
    return smoothstep(min(d, t) + r, 0.012, 0), smoothstep(o, 0, 0.8)
m    = form()
soft = fbm(freq=6, octaves=8, gain=0.69, seed=398)
p    = rub_off(height=g.height, area=m.line_, density=soft, amount=0.05 + 0.5 * wear, size=0.005, patch=0.08, patchy=0.9, seed=405)
drop = scatter(count=420, density=m.bay, size=0.02, scale=(0.08, 1), profile="dome", softness=1, rough=0.6, outline="natural", seed=412).height
oil  = max(drop.smoothstep(0.15, 0.4), (m.bay * soft * 1.7 - 0.62).smoothstep(0, 0.2) * 0.8)
tyre = scratches(count=7, bundle_size=5, bundle_width=0.02, fan=1, length=(0.15, 0.4), width=0.008, angle=80, angle_spread=30, curve=0.5, profile="round", breakup=0.3, seed=419)
d    = fine_detail(size=0.01, specks=0.4, pits=0.3, seed=426)
road = mix("#484848", "#7b7873", g.height * (0.4 + d.tone)) * (0.85 + 0.3 * soft)
white = mix("#cfcdc4", "#ebe9e0", d.tone)
material(relief=0.003, tile_size=7.5, base=surface(albedo=mix(mix(road, white, p.coat), "#262524", max(oil * 0.75, tyre * 0.5)), metallic=0, roughness=mix(0.92, 0.7 + 0.1 * d.tone, p.coat) - 0.45 * oil, height=0.6 * g.height + 0.16 * p.coat))
