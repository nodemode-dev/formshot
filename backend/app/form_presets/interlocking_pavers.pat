# Interlocking pavers, 1.4 m across: zigzag blocks that lock together, red and grey concrete, sand joints
moss  = 0.3        # moss in the joints
worn  = 0.5        # polish by feet and wheels
@pixel(units=8, out="height id uv")
def lay(x, y):
    z = 0.16 * (abs((y * 2) % 2 - 1) * 2 - 1)
    u = x + z
    i = floor(u)
    v = y / 2 + 0.5 * (i % 2)
    j = floor(v)
    a, b = u - i, (v - j) * 2
    e = min(min(a, 1 - a), min(b, 2 - b))
    return smoothstep(e, 0.025, 0.09), 1 + (i + 8) % 8 + 8 * (j % 4), (a, b / 2)
t    = lay()
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.55, pits=0.35, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
lump = fbm(freq=26, octaves=5, gain=0.6, seed=6)
face = t.height.smoothstep(0.06, 0.35)
stone = ramp(r, [(0.0, "#8a5145"), (0.33, "#9d6153"), (0.67, "#77453b"), (1.0, "#6e6a66")]) * (0.5 + d.tone)
grow = (soft - 0.72 + 0.45 * moss).smoothstep(0, 0.1)
fuzz = fbm(freq=100, octaves=5, gain=0.95, seed=8)
sand = mix(mix("#6b6152", "#9d917b", d.tint), mix("#3b4a1c", "#86993f", fuzz), grow)
walk = fbm(freq=3, octaves=6, gain=0.6, seed=9).smoothstep(0.35, 0.65) * worn
material(relief=0.014, tile_size=1.4, base=surface(albedo=mix(sand, stone, face), roughness=mix(0.95, 0.84 - 0.4 * walk, face), height=mix(0.2 + 0.1 * fuzz * grow, 0.7 * t.height + 0.12 * q + 0.1 * lump, face) + 0.05 * d.height))
