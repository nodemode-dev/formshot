# Breeze block, square in diamond, 1.2 m across: screen wall of cast blocks, a square ring turned on its point inside each frame, sun-bleached coral pink
dust = 0.4         # dust on the ledges
stains = 0.4       # rain stains
@pixel(units=3, out="on id lip")
def lay(x, y):
    x, y = (x + 0.5) % 3, (y + 0.5) % 3
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    ax, ay = abs(px), abs(py)
    e = max(ax, ay) - 0.44
    q = (ax + ay)
    e = max(e, 0.045 - abs(q - 0.44))
    e = max(e, 0.04 - abs(max(ax, ay) - 0.13) - 0.0)
    e = e + 0.005 * fbm(x, y, 0.08, 0.08, 41)
    return smoothstep(e, -0.012, 0.012), 1 + i + 3 * j, smoothstep(min(0.5 - ax, 0.5 - ay), 0.003, 0.010)
w    = lay()
d    = fine_detail(size=0.02, specks=0.45, pits=0.5, seed=941)
soft = fbm(freq=5, octaves=9, gain=0.66, seed=942)
own  = tile_random(w.id, seed=943).value
wall = mix("#c98f7c", "#dcab97", 0.5 * own + 0.5 * soft) * (0.55 + 0.9 * d.tone)
run  = warp(aniso_noise(scale=(40, 3), octaves=5, gain=0.65, seed=944), amount=0.01, freq=8, seed=945).smoothstep(0.5, 0.75)
wall = mix(wall, "#8d6456", 0.6 * stains * run)
wall = mix(wall, "#a39a88", dust * soft.smoothstep(0.45, 0.7) * 0.7) * (0.55 + 0.45 * w.lip)
wall = mix("#26241f", wall, w.on)
material(relief=0.09, tile_size=1.2, base=surface(albedo=wall, roughness=0.92, height=(0.92 + 0.08 * own) * w.on - 0.05 * (1 - w.lip) + 0.02 * d.height * w.on))
