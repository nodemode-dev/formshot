# Zebra crossing, 4 m across: broad white bars painted across the road, worn thin in the wheel tracks, black asphalt between
worn = 0.4         # paint worn off
dirt = 0.35        # tyre marks and dust
@pixel(units=8, out="mark kind")
def lay(x, y):
    n = 0.025 * fbm(x, y, 0.3, 0.3, 3) + 0.015 * fbm(x, y, 2, 2, 4)
    a = x - 2 * floor(x / 2) + n
    return (a > 0.5 and a < 1.5) + 0, 0
w    = lay()
cloud = fbm(freq=18, octaves=6, gain=0.65, seed=2061)
soft = fbm(freq=3, octaves=9, gain=0.66, seed=2062)
raw  = (0.5 * soft + 0.8 * cloud - 0.15).clamp()
a    = aggregate(size=0.0035, smallest=0.00088, amount=1, large=0.4, proud=1, rough=0.8, expose=0.35 + 0.65 * raw, seed=2063)
fine = fine_detail(size=0.04, specks=0.35, pits=0.15, seed=2064)
rock = ramp(tile_random(a.id, seed=2065).value, [(0, "#4d4b48"), (0.333, "#6f6b65"), (0.667, "#8f8a80"), (1, "#5b5854")])
wall = mix("#33312f", rock, a.stone * (0.45 + 0.55 * raw)) * (0.55 + 0.9 * fine.tone) * (0.8 + 0.4 * soft) * (1 - 0.6 * a.hole)
crk  = fractures(mode="lines", count=3, width=0.003, wiggle=0.6, branches=0.7, seed=2067).depth
r    = rub_off(a.height, area=w.mark, hole=max(a.hole, crk), id=a.id, amount=0.9 * worn, size=0.7 * 0.0035, patch=0.08, tops=0.8, patchy=1, seed=2068)
trk  = aniso_noise(scale=(6, 1), octaves=4, gain=0.6, seed=2069).smoothstep(0.45, 0.8)
paint = "#e1ded5" * (0.55 + 0.9 * fine.tone)
paint = mix(paint, "#6a665f", (dirt * (0.7 * trk + 0.6 * cloud.smoothstep(0.45, 0.7)) + 0.3 * r.thin).clamp(0, 0.8))
wall = mix(wall, paint, r.coat)
wall = mix(wall, "#2a2826", 0.75 * crk)
material(relief=0.008, tile_size=4, base=surface(albedo=wall, roughness=mix(0.92, 0.62, r.coat), height=r.height - 0.4 * crk))
