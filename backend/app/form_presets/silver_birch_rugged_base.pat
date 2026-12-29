# Old silver birch base, 70 cm across: white skin burst open into black rugged diamonds near the foot of an old trunk

burst = 0.5        # share of black cracks
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="open rim")
def split_skin(x, y):
    best, rim = 0, 0
    for lay in range(2):
        for m in range(3):
            for n in range(3):
                px, py = x + 0.5 * lay, (y + 0.9 * lay) * 0.6
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 5) % 5, (j + 3) % 3
                s = 661 + 9 * lay
                if rnd(a, b, s) < 0.35 + 0.65 * burst:
                    dx = px - i - 0.3 - 0.4 * rnd(a, b, s + 1) + 0.12 * fbm(x, y, 0.5, 0.7, s + 2, 5)
                    dy = (py - j - 0.3 - 0.4 * rnd(a, b, s + 3)) + 0.08 * fbm(x, y, 0.5, 0.5, s + 4, 5)
                    c = 0.28 + 0.5 * rnd(a, b, s + 5)
                    e = 1 - (abs(dx) * 1.25 + abs(dy)) / c
                    best = max(best, e)
    return smoothstep(best, 0, 0.12), smoothstep(best, -0.25, -0.02) * smoothstep(best, 0.1, 0)
s    = split_skin()
rub  = broken_plates(size=0.06, smallest=0.01, stretch=1.5, angle=0, stray=0.8, amount=1, seed=671)
lent = scatter(count=260, shape="line", size=0.03, scale=(0.2, 1), aspect=0.08, angle=0, angle_spread=6, seed=672)
fib  = aniso_noise(scale=(5, 180), octaves=4, gain=0.7, seed=673)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, cracks=0.4, seed=674)
white = mix(mix("#c8c4ba", "#eeebe3", fib), "#8b867b", lent.height.smoothstep(0.1, 0.4) * 0.8) * (0.7 + 0.5 * d.tone)
white = mix(white, "#bf9a80", s.rim * 0.7)
black = palette(colors=[(0, "#3b352f"), (0.5, "#544c43"), (0.85, "#2e2925"), (1, "#6d6558")], size=0.05, seed=675) * (0.5 + 0.9 * d.tone)
material(relief=0.045 * (0.5 + depth), tile_size=0.7, base=surface(albedo=mix(white, black, s.open), roughness=mix(0.6, 0.92, s.open), height=mix(0.45 + 0.12 * s.rim + 0.03 * fib, 0.42 + 0.5 * rub.height, s.open) + 0.04 * d.height), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
