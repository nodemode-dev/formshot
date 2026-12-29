# Honey, poured, 14 cm across: thick golden strands folding onto themselves, sinking coils, clear amber with small bubbles
thick = 0.5        # how high the folds stand
depth = 0.5        # depth of the relief
@pixel(units=6, out="height glow")
def coils(x, y):
    best, g = 0, 0
    for k in range(4):
        j = floor(y) + k - 1
        m = j % 6
        ph = 6.2832 * rnd(m, 1, 368)
        c = j + 0.5 + 0.2 * sin(x * 3.1416 + ph) + 0.3 * sin(x * 1.0472 + ph * 3)
        sl = 0.2 * 3.1416 * cos(x * 3.1416 + ph)
        d = abs(y - c) / sqrt(1 + 0.75 * sl * sl)
        w = 0.46
        if d < w:
            q = sqrt(1 - (d / w) ** 2)
            h = 0.12 + 0.5 * q + 0.2 * (0.5 + 0.5 * sin(x * 3.1416 + ph * 2 + 2 * k)) + 0.1 * rnd(m, 2, 378)
            if h > best:
                best, g = h, q
    return best, g
p    = coils()
h2   = p.height.blur(0.006)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=388)
bub  = scatter(count=260, size=0.005, scale=(0.15, 1), softness=1, seed=398)
material(relief=0.05, tile_size=0.14, base=surface(albedo=mix(ramp(0.75 * h2 + 0.3 * soft, [(0.15, "#8a4206"), (0.45, "#c9770f"), (0.75, "#eba62e"), (1, "#f5cb6c")]), "#f7dc9a", bub.height * 0.5),
    roughness=0.05 + 0.04 * soft, height=((0.5 + thick) * 0.8 * h2 + 0.015 * bub.height) * (0.4 + 1.2 * depth)))
