# Portuguese pavement, 2 m across: black and white limestone cubes laid in waves, split faces polished by shoes
moss  = 0.3        # moss in the joints
worn  = 0.5        # polish by feet and wheels
@pixel(units=40, out="height id uv dark")
def lay(x, y):
    d, who = cells(x, y, 0.95, 3)
    d += 0.03 * fbm(x, y, 0.3, 0.3, 4)
    cx, cy = floor(x) + 0.5, floor(y) + 0.5
    w = (y + 3.2 * sin(6.2832 * x / 20)) / 10
    return smoothstep(d, 0.05, 0.2), 1 + floor(who * 9999), (0.5, 0.5), abs((w - floor(w)) - 0.5) < 0.25
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.55, pits=0.35, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
lump = fbm(freq=26, octaves=5, gain=0.6, seed=6)
face = t.height.smoothstep(0.06, 0.35)
stone = ramp(r, [(0.0, "#dad5c8"), (0.33, "#e6e2d7"), (0.67, "#c9c3b4"), (1.0, "#efeae0")]) * (0.5 + d.tone)
stone = mix(stone, "#2f3032" * (0.6 + 0.9 * d.tone), t.dark)
grow = (soft - 0.72 + 0.45 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=100, octaves=5, gain=0.95, seed=8)
sand = mix(mix("#6b6152", "#9d917b", d.tint), mix("#3b4a1c", "#86993f", fuzz), grow)
walk = fbm(freq=3, octaves=6, gain=0.6, seed=9).smoothstep(0.35, 0.65) * worn
material(relief=0.014, tile_size=2, base=surface(albedo=mix(sand, stone, face), roughness=mix(0.95, 0.84 - 0.4 * walk, face), height=mix(0.2 + 0.1 * fuzz * grow, 0.7 * t.height + 0.12 * q + 0.1 * lump, face) + 0.05 * d.height))
