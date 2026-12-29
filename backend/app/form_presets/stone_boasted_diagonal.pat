# Boasted stone, 50 cm across: yellow sandstone dressed with a broad chisel: slanting rows of parallel cuts, each row a little off the last

bite = 0.6         # how deep the chisel bit
@pixel(units=30, out="cut row lit")
def boast(x, y, k):
    s = (x + y) + 0.12 * noise(x, y, 3, 3, 1301)
    row = floor(s / 5)
    f = s / 5 - row
    r = (row + 48) % 6
    t = (y - x) + 0.6 * noise(x, y, 5, 5, 1302 ) + 0.25 * r
    n = floor(t * 1.2)
    g = t * 1.2 - n
    m = (n + 360) % 36
    h = rnd(m, r, 1303)
    cut = g ** 0.7 * (0.55 + 0.45 * h)
    end = min(f, 1 - f) - 0.05 * rnd(m, r, 1304)
    return cut * smoothstep(end, 0, 0.05), r + 1, h
c = boast(k=1)
d = fine_detail(size=0.02, specks=0.5, pits=0.2, seed=1306)
rock_ = palette(colors=[(0, "#c4ad84"), (0.45, "#d2bf99"), (0.75, "#b39a70"), (0.93, "#a98a62")], size=0.2, seed=1307) * (0.58 + 0.84 * d.tone)
sand = fbm(freq=120, octaves=4, gain=0.9, seed=1308)
dirt = (0.35 - c.cut).smoothstep(0, 0.35)
stone = mix(rock_, "#8a6e48", 0.4 * dirt) * (0.8 + 0.4 * sand)
material(relief=0.012, tile_size=0.5, base=surface(albedo=stone, roughness=0.88 + 0.08 * d.tone, height=0.3 + bite * 0.6 * c.cut + 0.1 * d.height + 0.05 * sand))
