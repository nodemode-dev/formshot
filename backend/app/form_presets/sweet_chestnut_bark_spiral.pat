# Sweet chestnut bark, 80 cm across: long brown ridges winding round the old trunk in a slow spiral, split and joined like twisted rope

depth = 0.6        # depth of the furrows
rain = 0.08        # wet after rain
@pixel(units=9, out="d who along")
def wound(x, y):
    px = x + 0.42 * y / 1.0 * 0 + 0.3 * fbm(x, y, 3, 5, 431, 4)
    u, v = px + y * (4 / 9), y / 3
    near, far, who, al = 9, 9, 0, 0
    for m in range(4):
        for n in range(4):
            i, j = floor(u) + m - 1, floor(v) + n - 2
            w = floor(j / 3)
            a, b = (i - 4 * w + 90) % 9, (j + 30) % 3
            qx = u - i - 0.2 - 0.6 * rnd(a, b, 432)
            qy = (v - j - rnd(a, b, 433)) * 0.55
            r = hypot(qx, qy)
            if r < near:
                far, near, who, al = near, r, 1 + a + 9 * b, qx
            elif r < far:
                far = r
    return far - near, who, al
w    = wound()
fib  = aniso_noise(scale=(110, 9), octaves=5, gain=0.7, seed=434)
big  = (w.d + 0.16 * (fib - 0.5)).smoothstep(0.0, 0.34)
crk  = worley(scale=18, stretch=3, bend=0.7, seed=435)
split = (0.1 - crk.border).smoothstep(0, 0.09)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, cracks=0.4, seed=436)
r    = tile_random(w.who, seed=437).value
bark = ramp(0.6 * r + 0.4 * fib, [(0, "#6b5644"), (0.5, "#8a7259"), (1, "#a18c73")]) * (0.3 + 0.35 * big + 0.75 * d.tone)
h    = big * (0.75 + 0.25 * r) - 0.18 * split * big + 0.1 * fib
material(relief=0.03 + 0.05 * depth, tile_size=0.8, base=surface(albedo=mix("#2e241b", bark, big.smoothstep(0.02, 0.35)), roughness=0.9, height=h + 0.06 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
