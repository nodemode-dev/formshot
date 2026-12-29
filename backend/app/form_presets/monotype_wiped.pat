# Monotype, 40 cm across: roller texture of blue black ink, wiped with a rag in sweeping arcs, grass stems and seed heads left as pale ghosts
wiped = 0.5        # how much was wiped away
roll = warp(fbm(freq=40, octaves=4, gain=0.8, seed=2041), amount=0.006, freq=20, seed=2042)
z    = fbm(freq=3, octaves=5, seed=2043)
rag  = scratches(count=int(4 + 26 * wiped), bundle_size=24, bundle_width=0.06, fan=3, length=(0.2, 0.5), width=0.004, width_var=0.6, angle=20, angle_spread=60, curve=0.7, profile="round", seed=2044)
@pixel(units=8, out="st sh")
def grass(x, y):
    st, sh = 0, 9
    for m in range(5):
        i = floor(x) + m - 2
        a = i % 8
        lean = 1.4 * (rnd(a, 1, 2045) - 0.5)
        y0 = 8 * rnd(a, 2, 2045)
        d = y0 - y
        d -= 8 * floor(d / 8)
        ln = 4.2 + 3 * rnd(a, 3, 2045)
        t = d / ln
        c = i + rnd(a, 4, 2045) + lean * t * t
        if t < 1:
            st = max(st, smoothstep(abs(x - c), 0.045 * (1.15 - t), 0.02 * (1.15 - t)))
        for k in range(7):
            tk = 0.62 + 0.055 * k
            s = 1 - 2 * (k % 2)
            px, py = x - i - rnd(a, 4, 2045) - lean * tk * tk, d - tk * ln
            u, v = px * s * 0.75 + py * 0.66, py * 0.75 - px * s * 0.66
            u -= 0.2
            sh = min(sh, hypot(u / 0.2, v / 0.075))
    return st, smoothstep(sh, 1.05, 0.8)
g    = grass()
lf   = max(g.st, g.sh)
out_ = max(lf.blur(0.003) - lf, 0).clamp()
tooth = fbm(freq=60, octaves=4, gain=0.75, seed=2046)
ink  = (0.78 + 0.5 * (roll - 0.5) + 0.3 * (z - 0.5) - 0.75 * rag.smoothstep(0.05, 0.5)).clamp(0.04, 0.96)
ink  = (ink * (1 - 0.9 * lf * (0.7 + 0.6 * roll)) + 0.9 * out_).clamp(0, 0.96)
paper = mix("#e4ddcc", "#eee8da", tooth)
material(relief=0.001, tile_size=0.4, base=surface(albedo=mix(paper, mix("#1f2f3f", "#274a58", z), ink), roughness=0.78 - 0.3 * ink + 0.1 * tooth, height=0.4 * tooth + 0.3 * ink + 0.05 * roll))
