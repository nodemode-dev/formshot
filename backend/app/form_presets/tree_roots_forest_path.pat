# Tree roots over a path, 2 m across: bare polished roots creeping and forking over trodden brown earth, needles and dust caught behind them

roots = 0.55       # how many roots
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=6, out="h c")
def creeping(x, y):
    best, cc = 0, 0
    for g in range(5):
        bx = 0.95 * noise(x, y, 3.4, 3.4, 821 + g) + 0.14 * noise(x, y, 1.3, 1.3, 831 + g)
        q = (x * 0.5 if g == 0 else y * 0.5 if g == 1 else (x + y) * 0.5 if g == 2 else (x - y) * 0.5 if g == 3 else y * 0.6667) + bx * 0.55 + 0.23 * g
        i = floor(q)
        fat = smoothstep(noise(x, y, 3.4, 3.4, 841 + g), 0.5 - 1.2 * roots, 1.1 - 0.9 * roots)
        w = 0.13 * fat * (1 + 0.25 * noise(x, y, 0.7, 0.7, 851 + g)) * (1 if g < 4 else 0.6)
        c = abs(q - i - 0.5) / max(w, 0.001)
        if c < 1 and w > 0.012:
            h = sqrt(1 - c * c) * w / 0.13
            if h > best:
                best, cc = h, c
    return best, cc
a    = creeping()
h    = a.h
on   = h.smoothstep(0.1, 0.22)
fib  = fbm(freq=22, octaves=6, gain=0.72, seed=832)
d    = fine_detail(size=0.02, specks=0.45, pits=0.35, cracks=0.3, seed=833)
peb  = scatter(count=300, shape="pebble", size=0.012, scale=(0.2, 1), rough=0.5, seed=834)
lit  = debris(size=0.03, smallest=0.006, wide=0.04, amount=0.6, bend=0.5, density=1 - on, seed=835)
soil = palette(colors=[(0, "#5b4532"), (0.5, "#765b42"), (0.85, "#8d7356"), (1, "#4a3829")], size=0.15, seed=836) * (0.5 + 0.8 * d.tone)
soil = mix(mix(soil, "#8f8573", peb.height.smoothstep(0.1, 0.3) * 0.7), mix("#6b4a2a", "#a87d4c", lit.tint), lit.cover * 0.85)
wood = mix("#6f5b48", "#b39a7d", 0.6 * h + 0.4 * fib) * (0.5 + 0.8 * d.tone)
material(relief=0.055 * (0.5 + depth), tile_size=2.0, base=surface(albedo=mix(soil, wood, on), roughness=mix(0.94, 0.55, on), height=max(0.05 * peb.height + 0.06 * lit.height + 0.03 * d.height + 0.05 * fib, 0.8 * h + 0.06 * fib)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
