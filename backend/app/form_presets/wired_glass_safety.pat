# Wired glass, 20 cm across: pale rolled fire glass with a square net of twisted wire inside, rippled cast face, old dirt
dirt = 0.3         # dirt on the pane
gloss = 0.5        # how glossy it is
@pixel(units=8, out="wire up")
def net(x, y):
    a = x - floor(x) - 0.5 + 0.03 * sin(y * 1.5708 + 1)
    b = y - floor(y) - 0.5 + 0.03 * sin(x * 1.5708 + 2)
    tw = 0.5 + 0.5 * sin(y * 25.13 + a * 60)
    tv = 0.5 + 0.5 * sin(x * 25.13 + b * 60)
    na = smoothstep(abs(b), 0.16, 0.05)
    w1 = smoothstep(abs(a), 0.034 + 0.02 * na, 0.02 + 0.02 * na)
    w2 = smoothstep(abs(b), 0.034, 0.02)
    return max(w1 * (0.6 + 0.4 * tw), w2 * (0.6 + 0.4 * tv)), max(w1, w2)
p    = net()
ham  = warp(worley(scale=26, bend=0.5, seed=404).f1, amount=0.01, seed=415)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=422)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=431)
g    = (0.6 * soft + 0.4 * fine - 0.68 + 0.35 * dirt).smoothstep(0, 0.2)
material(relief=0.006, tile_size=0.2, base=surface(albedo=mix(mix(mix("#8fa8a4", "#d2e0dc", 0.6 * ham + 0.4 * soft), mix("#42474a", "#8b9294", p.wire), p.up * 0.9), "#8d836c", g * 0.45),
    roughness=((0.07 + 0.06 * ham + 0.4 * g) * (1.5 - gloss)).clamp(0.02, 1), height=0.6 * ham + 0.12 * p.up + 0.1 * soft))
