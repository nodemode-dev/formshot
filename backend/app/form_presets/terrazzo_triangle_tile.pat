# Terrazzo triangle tile, 1.4 m across: large precast triangles in four grounds, ink, brick, mustard and white, with marble chips
polish = 0.7       # how shiny the ground stone is
vary   = 0.4       # how much one piece differs from the next
shades = ["#30363d", "#9c4b37", "#c79c45", "#d6d1c4"]
chips_ = ["#e0dcd0", "#2b2b2c", "#b9a98a", "#7f8a8c"]
@pixel(units=5, out="height id kind_color chip chip_color strip")
def lay(x, y):
    strip = 0
    p, q = x - floor(x), y - floor(y)
    i, j = floor(x), floor(y)
    g = (i + j) % 2
    if g:
        p = 1 - p
    side = p + q > 1
    e = min(min(min(p, 1 - p), min(q, 1 - q)), abs(p + q - 1) * 0.7071)
    me = 1 + i + 5 * j + 25 * side
    k = floor(4 * rnd(me, 3, 12))
    d1, w1 = cells(x, y, 0.1, 659)
    d2, w2 = cells(x, y, 0.035, 717)
    a = smoothstep(d1, 0.0100, 0.0130) * (w1 > 0.72)
    b = smoothstep(d2, 0.0035, 0.0056) * (w2 > 0.6)
    w = w1 * 7.3 - floor(w1 * 7.3)
    if a < 0.5:
        w = w2 * 5.7 - floor(w2 * 5.7)
    return smoothstep(e, 0.012, 0.024), me, shades[k], max(a, b), chips_[floor(w * 4)], strip
t    = lay()
r    = tile_random(t.id, seed=303).value
d    = fine_detail(size=0.03, specks=0.4, pits=0.35, seed=34)
walk = fbm(freq=4, octaves=7, gain=0.62, seed=556)
paste = t.kind_color * (0.8 + 0.4 * d.tone) * (1 + vary * (r - 0.5))
stone = t.chip_color * (0.75 + 0.5 * d.tint)
floor_ = mix(paste, stone, t.chip)
joint = mix("#6d675d", "#8f887b", d.tone)
seam = 1 - t.height * (1 - t.strip)
material(relief=0.0012, tile_size=1.4, base=surface(albedo=mix(floor_, joint, seam), 
    roughness=mix(0.55 - 0.42 * polish + 0.12 * walk + 0.05 * d.tone - 0.03 * t.chip, 0.85, seam), height=0.7 * (1 - seam) + 0.05 * t.chip + 0.06 * d.height))
