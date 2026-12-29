# Punched stone, 40 cm across: grey granite roughed out with the point: long furrows of peck marks with broken ridges left between

bite = 0.6         # depth of the furrows
@pixel(units=12, out="deep pit")
def point(x, y):
    t = y + 0.16 * noise(x, y, 2.5, 1.5, 1311) + 0.05 * noise(x, y, 0.5, 0.5, 1312)
    k = floor(t)
    r = (k + 24) % 12
    f = t - k
    q = x * 3 + rnd(r, 0, 1313) * 3
    n = floor(q)
    m = (n + 72) % 36
    px = q - n - 0.5 - 0.3 * (rnd(m, r, 1314) - 0.5)
    py = (f - 0.5) * 2.4 - 0.4 * (rnd(m, r, 1315) - 0.5)
    pit = max(1 - hypot(px * 1.3, py) * (1.1 + 0.5 * rnd(m, r, 1316)), 0)
    return 1 - abs(2 * f - 1), pit
p = point()
d = fine_detail(size=0.02, specks=0.7, pits=0.2, seed=1318)
rock_ = palette(colors=[(0, "#8f8e8a"), (0.45, "#a09f9a"), (0.75, "#7d7d7b"), (0.93, "#9a8f7c")], size=0.2, seed=1319) * (0.58 + 0.84 * d.tone)
chip = broken_plates(size=0.05, stretch=1.2, stray=1, amount=0.5, seed=1320)
grains_ = worley(scale=110, bend=0.5, seed=1321)
stone = rock_ * (0.72 + 0.5 * tile_random(grains_.id, seed=1322).value)
stone = mix(stone, "#e0ded8", 0.55 * p.pit.smoothstep(0.35, 0.85))
material(relief=0.03, tile_size=0.4, base=surface(albedo=stone, roughness=0.82 + 0.12 * d.tone, height=0.6 - bite * (0.35 * p.deep + 0.4 * p.pit) + 0.2 * chip.height + 0.06 * d.height))
