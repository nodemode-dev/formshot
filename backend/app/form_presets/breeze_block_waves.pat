# Breeze block, linked waves, 1.2 m across: S-curves cast in every block that join to long upright waves across the screen, raw grey concrete
dust = 0.4         # dust on the ledges
stains = 0.4       # rain stains
@pixel(units=3, out="on id lip")
def lay(x, y):
    x, y = (x + 0.5) % 3, (y + 0.5) % 3
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    ax, ay = abs(px), abs(py)
    e = max(ax, ay) - 0.44
    e = max(ax, ay) - 0.468
    s = 0.21 * sin(6.2831853 * py)
    k = sqrt(1 + (1.32 * cos(6.2831853 * py)) ** 2)
    for q in range(5):
        c = (q - 2) * 0.333
        e = max(e, 0.042 - abs(px - c - s) / k)
    e = e + 0.005 * fbm(x, y, 0.08, 0.08, 11)
    return smoothstep(e, -0.012, 0.012), 1 + i + 3 * j, smoothstep(min(0.5 - ax, 0.5 - ay), 0.003, 0.010)
w    = lay()
d    = fine_detail(size=0.02, specks=0.45, pits=0.5, seed=961)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=962)
own  = tile_random(w.id, seed=963).value
wall = mix("#a5a198", "#bfbab0", 0.5 * own + 0.5 * soft) * (0.55 + 0.9 * d.tone)
run  = warp(aniso_noise(scale=(40, 3), octaves=5, gain=0.65, seed=964), amount=0.01, freq=8, seed=965).smoothstep(0.5, 0.75)
wall = mix(wall, "#6d685e", 0.6 * stains * run)
wall = mix(wall, "#a39a88", dust * soft.smoothstep(0.45, 0.7) * 0.7) * (0.55 + 0.45 * w.lip)
wall = mix("#26241f", wall, w.on)
material(relief=0.09, tile_size=1.2, base=surface(albedo=wall, roughness=0.92, height=(0.92 + 0.08 * own) * w.on - 0.05 * (1 - w.lip) + 0.02 * d.height * w.on))
