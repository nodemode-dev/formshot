# Terrazzo checker with giant chips, 1.8 m across: palm-sized marble slabs float in dark and light cement squares, venetian palladiana checkerboard
polish = 0.8       # how shiny the ground stone is
vary   = 0.4       # how much one piece differs from the next
shades = ["#3a3d40", "#c9c1b0"]
chips_ = ["#8f3f36", "#dad3c4", "#4f6d5c", "#c79c62", "#8d9499", "#d9b8a8"]
@pixel(units=4, out="height id kind_color chip chip_color strip")
def lay(x, y):
    strip = 0
    i, j = floor(x), floor(y)
    p, q = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(p), abs(q))
    me = 1 + i + 4 * j
    k = (i + j) % 2
    d1, w1 = cells(x, y, 0.36, 485)
    d2, w2 = cells(x, y, 0.045, 779)
    a = smoothstep(d1, 0.0360, 0.0468) * (w1 > 0.5)
    b = smoothstep(d2, 0.0045, 0.0072) * (w2 > 0.75)
    w = w1 * 7.3 - floor(w1 * 7.3)
    if a < 0.5:
        w = w2 * 5.7 - floor(w2 * 5.7)
    return smoothstep(e, 0.008, 0.02), me, shades[k], max(a, b), chips_[floor(w * 6)], strip
t    = lay()
r    = tile_random(t.id, seed=289).value
d    = fine_detail(size=0.03, specks=0.4, pits=0.35, seed=496)
walk = fbm(freq=4, octaves=7, gain=0.62, seed=862)
paste = t.kind_color * (0.8 + 0.4 * d.tone) * (1 + vary * (r - 0.5))
stone = t.chip_color * (0.75 + 0.5 * d.tint)
floor_ = mix(paste, stone, t.chip)
joint = mix("#6d675d", "#8f887b", d.tone)
seam = 1 - t.height * (1 - t.strip)
material(relief=0.0012, tile_size=1.8, base=surface(albedo=mix(floor_, joint, seam), 
    roughness=mix(0.55 - 0.42 * polish + 0.12 * walk + 0.05 * d.tone - 0.03 * t.chip, 0.85, seam), height=0.7 * (1 - seam) + 0.05 * t.chip + 0.06 * d.height))
