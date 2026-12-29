# Crocodile-cracked asphalt, 1.8 m across: tired road broken into small scales along both wheel tracks, dust in the seams, sound bleached asphalt between them
broken = 0.6       # how far the cracks have spread
dust = 0.4         # pale dust in the cracks
@pixel(units=10, out="tr")
def track(x, y):
    return smoothstep(min(abs(x - 2.6), abs(x - 7.4)) + 0.7 * fbm(x, y, 2.5, 2.5, 6, 5, 0.6), 1.7, 0.7)
trk  = track()
zone = (trk + 0.9 * (fbm(freq=3, octaves=6, gain=0.55, seed=1901) - 0.5) - 0.85 + 0.9 * broken).smoothstep(0, 0.25) * trk.smoothstep(0, 0.3)
net  = fractures(mode="network", scale=15, width=0.006, width_var=0.6, wiggle=0.35, branches=0.15, rough=0.5, seed=1902)
wob  = fbm(freq=40, octaves=5, gain=0.7, seed=1903)
open1 = (0.0012 + 0.0034 * zone * wob - net.dist).smoothstep(-0.0004, 0.0006) * zone.smoothstep(0.05, 0.3)
plate = tile_random(net.id, seed=1904).value * zone
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=1905)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=1906)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.0038, smallest=0.00095, amount=1, large=0.4, proud=1, rough=0.8, expose=0.35 + 0.65 * raw, seed=1907)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=1908)
rock = ramp(tile_random(a.id, seed=1909).value, [(0, "#6f6c67"), (0.333, "#918c84"), (0.667, "#aaa499"), (1, "#7d7972")])
wall = mix("#4b4844", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
near = net.dist.smoothstep(0.011, 0.002) * zone
grit = fine_detail(size=0.006, specks=0.8, pits=0.4, seed=1909)
wall = wall * (0.80 + 0.45 * plate)
wall = mix(wall, mix("#9c9280", "#c4baa5", grit.tint) * (0.4 + grit.tone), (dust * 1.3 * near).clamp(0, 0.8))
wall = mix(wall, "#2a2724", 0.92 * open1)
material(relief=0.008, tile_size=1.8, base=surface(albedo=wall, roughness=0.92, height=a.height + 0.9 * plate - 0.7 * trk - 0.35 * near - 1.1 * open1))
