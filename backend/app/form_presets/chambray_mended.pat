# Washed chambray with sashiko mending, 30 cm across: pale blue cotton, rows of white running stitch in crossing rings
fade = 0.5         # washed-out patches
w    = weave(count=300, rows=290, width=1.0, rough=0.5, fibres=8, hairs=0.15, seed=1)
@pixel(units=6, out="thread")
def sashiko(x, y):
    best = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            if (i + j) % 2 == 0:
                dx, dy = x - i - 0.5, y - j - 0.5
                r, a = hypot(dx, dy), atan2(dy, dx) / 6.2832 * 20
                on = smoothstep(abs(a - floor(a) - 0.5), 0.34, 0.26)
                best = max(best, on * sqrt(max(1 - ((r - 0.98) / 0.045) ** 2, 0)))
    return best
s    = sashiko()
soft = fbm(freq=5, octaves=7, gain=0.66, seed=2)
r    = tile_random(w.id, seed=3).value
cloth = mix(mix("#4a6788", "#8fabc6", w.tone), mix("#b9c4cc", "#e6e9e8", w.tone), w.across * 0.55) * (0.84 + 0.14 * r)
cloth = mix(cloth, "#d3dbdf", soft.smoothstep(0.5, 0.75) * fade * 0.6)
ply  = waves(shape="sine", freq=(64, 64))
dip  = s.blur(0.006) * 0.35
material(relief=0.005, tile_size=0.3, base=surface(albedo=mix(cloth, mix("#c9c5ba", "#f5f2e8", ply), s.smoothstep(0.05, 0.4)), roughness=0.85 - 0.12 * s, height=0.35 + 0.08 * w.height + 0.12 * soft - dip + 0.42 * s))
