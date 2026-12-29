# Baguettes side by side, 40 cm across: crisp golden sticks lying in a row, slanted slashes with raised ears, floured seams
flour = 0.4        # flour on the crust
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id cut ear")
def sticks(x, y):
    x2 = x + 0.4
    i = floor(x2) % 5
    a = x2 - floor(x2) - 0.5 + 0.025 * noise(x, y, 0.8, 0.8, 231)
    w = 0.47 + 0.02 * sin(y * 1.2566 + 6 * rnd(i, 1, 239))
    d = sqrt(max(1 - (a / w) ** 2, 0))
    v = y + 5 * rnd(i, 2, 250) - 1.5 * a
    v = v * 0.8 + 0.3
    j = floor(v)
    f = (v - j - 0.5) / 0.8
    k = smoothstep(abs(a), 0.36, 0.26)
    wd = 0.17 * sqrt(max(1 - (a / 0.34) ** 2, 0))
    cut = smoothstep(abs(f), wd, wd - 0.05) * (wd > 0.01)
    ear = smoothstep(abs(f + wd), 0.07, 0) * k
    return d, 1 + i, cut, ear
p    = sticks()
r    = tile_random(p.id, seed=257).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=266)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=274)
crumb = fbm(freq=50, octaves=4, gain=0.8, seed=285)
blis = scatter(count=1200, size=0.006, scale=(0.2, 1), softness=1, seed=292)
crust = ramp(0.4 * soft + 0.3 * r + 0.4 * p.height * 0.6 + 0.35 * p.ear, [(0.15, "#e2b066"), (0.45, "#c98739"), (0.75, "#9c5a20"), (1, "#6a3712")])
dust = (0.6 * soft + 0.4 * fine - 0.6 + 0.25 * flour).smoothstep(0, 0.15) * (1 - p.cut)
material(relief=0.07, tile_size=0.4, base=surface(albedo=(mix(mix(mix(crust, "#ecd0a0", p.cut * (0.4 + 0.5 * crumb)), "#efe5d3", dust * 0.6), "#4a2a10", p.height.smoothstep(0.3, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=301).value),
    roughness=0.5 + 0.25 * max(dust, p.cut) + 0.1 * fine, height=(0.85 * p.height.pow(0.8) + 0.08 * p.ear - 0.07 * p.cut + 0.02 * crumb * p.cut + 0.03 * blis.height) * (0.4 + 1.2 * depth)))
