# Quarry face with drill holes, 2 m across: split quarry wall with a row of half-round drill channels running straight down through the broken rock

channels = 6       # drill channels across (3 to 10)
@pixel(units=1, out="dist near")
def drills(x, y, n):
    t = x * n + 0.06 * noise(0, floor(x * n), 1, 1, 1391)
    f = abs(t - floor(t) - 0.5)
    return f / n, floor(t) + 1
c = drills(channels)
gone = fbm(freq=3, octaves=6, gain=0.55, seed=1392)
bore = (0.017 - c.dist).smoothstep(0, 0.004) * (gone > 0.36)
hollow = (1 - (c.dist / 0.018).pow(2)).clamp().pow(0.5) * (gone > 0.36)
f = broken_plates(size=0.26, stretch=1.6, angle=270, stray=0.7, amount=0.8, small=0.5, seed=1393)
turn = aniso_noise(scale=(4, 200), octaves=2, seed=1394)
d = fine_detail(size=0.02, specks=0.8, pits=0.12, seed=1395)
rock_ = palette(colors=[(0, "#b98d80"), (0.45, "#c99f91"), (0.75, "#a5796d"), (0.93, "#d4b2a2")], size=0.2, seed=1396) * (0.58 + 0.84 * d.tone)
g = worley(scale=130, bend=0.5, seed=1397)
stone = rock_ * (0.7 + 0.55 * tile_random(g.id, seed=1398).value)
stone = mix(stone, "#a5563a", 0.35 * fbm(freq=4, octaves=6, seed=1399).smoothstep(0.55, 0.7))
stone = mix(stone, "#e1d5cb", bore * 0.55)
rockface = 0.35 + 0.5 * f.height + 0.25 * gone
material(relief=0.06, tile_size=2, base=surface(albedo=stone, roughness=0.84 + 0.1 * d.tone, height=mix(rockface, 0.52 - 0.42 * hollow + 0.03 * turn, bore) + 0.03 * d.height))
