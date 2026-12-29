# Feathered art glass, 24 cm across: threads of opal and gold drawn over blue glass and combed into festoons, satin iridescent skin
comb = 0.6         # how far the threads were pulled
gloss = 0.5        # how glossy it is
@pixel(units=6, out="thread row")
def festoon(x, y):
    f = abs(2 * fract(x / 2) - 1)
    pull = comb * 1.7 * (abs(f) ** 2.6 - 0.3)
    g = abs(2 * fract(x / 2 + 0.5) - 1)
    v = y * 1.6667 + pull + 0.2 * noise(x, y, 2, 2, 651) + 0.05 * noise(x, y, 0.4, 0.4, 659)
    k = floor(v)
    w = 0.13 + 0.1 * rnd(k % 10, 1, 670) + 0.05 * noise(x, y, 0.8, 0.8, 677)
    c = v - k - 0.5
    t2 = smoothstep(abs(c - 0.36), 0.05, 0.02)
    return max(smoothstep(abs(c), w, w - 0.06), 0.7 * t2), k % 10
p    = festoon()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=686)
bub  = scatter(count=80, size=0.005, scale=(0.2, 1), softness=1, seed=694)
sheen = warp(fbm(freq=5, octaves=3, seed=705), amount=0.1, seed=712)
base_ = ramp(0.6 * sheen + 0.4 * soft, [(0.15, "#123f6b"), (0.45, "#1f6f94"), (0.7, "#3a8f9f"), (0.95, "#6f6fb4")])
thr  = mix("#d9a950", "#ece6d0", (p.row * 0.1 + 0.3 * sheen).smoothstep(0.3, 0.5))
material(relief=0.004, tile_size=0.24, base=surface(albedo=mix(base_, thr, p.thread * 0.92),
    roughness=((0.14 + 0.1 * soft + 0.08 * p.thread) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 + 0.14 * p.thread + 0.25 * soft + 0.1 * bub.height))
