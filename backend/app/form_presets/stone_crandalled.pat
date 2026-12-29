# Crandalled stone, 30 cm across: face struck with a toothed hammer both ways: crossed short lines that leave small lozenges between

bite = 0.55        # depth of the lines
@pixel(units=20, out="a b")
def lines(x, y):
    s = x + y + 0.3 * noise(x, y, 5, 5, 1441)
    t = x - y + 0.3 * noise(x, y, 5, 5, 1442)
    fs, ft = abs(s - floor(s) - 0.5) * 2, abs(t - floor(t) - 0.5) * 2
    us, ut = (floor(s) + 80) % 20, (floor(t) + 80) % 20
    ka = smoothstep(noise(us * 1.9, t, 1, 3, 1443), -0.45, 0.1)
    kb = smoothstep(noise(ut * 2.3, s, 1, 3, 1444), -0.45, 0.1)
    return smoothstep(fs, 0.45, 0) * ka, smoothstep(ft, 0.45, 0) * kb
l = lines()
d = fine_detail(size=0.02, specks=0.5, pits=0.2, seed=1446)
rock_ = palette(colors=[(0, "#a4614a"), (0.45, "#b6745a"), (0.75, "#8e503e"), (0.93, "#c08a6a")], size=0.2, seed=1447) * (0.58 + 0.84 * d.tone)
cut = max(l.a, l.b)
stone = mix(rock_, "#d9a78c", 0.4 * cut)
material(relief=0.012, tile_size=0.3, base=surface(albedo=stone, roughness=0.86 + 0.1 * d.tone, height=0.7 - bite * (0.4 * l.a + 0.4 * l.b).clamp() + 0.1 * d.height))
