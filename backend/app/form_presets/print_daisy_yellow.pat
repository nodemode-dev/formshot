# Daisy print cotton, 30 cm across: white daisies on yellow, printed on plain weave
washed = 0.3       # faded by washing
@pixel(units=6, out="color")
def print_(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    odd = (i + j) % 2
    r, a = hypot(px, py), atan2(py, px)
    c = "#dba637"
    if r < 0.16 + 0.24 * abs(cos(5 * a)) ** 0.6:
        c = "#f0ece2"
    if r < 0.12:
        c = "#8a5a1f"
    return c
p    = print_()
@pixel(units=128, out="height up")
def threads(x, y):
    i, j = floor(x), floor(y)
    top = (i + j) % 2
    f = (x - i) * (1 - top) + (y - j) * top - 0.5
    return sqrt(max(1 - (f / 0.56) ** 2, 0)), top
th   = threads()
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=2)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=3)
wrin = warp(fbm(freq=4, octaves=5, gain=0.5, mode="ridged", seed=4), amount=0.05, freq=3, octaves=3, seed=5)
ink  = mix(p.color.blur(0.0006), "#e6e1d6", (soft.smoothstep(0.35, 0.75) * 0.5 + (1 - th.up) * 0.2) * washed) * (0.72 + 0.2 * th.height + 0.25 * fuzz)
material(relief=0.006, tile_size=0.3, base=surface(albedo=ink, roughness=0.9, height=0.7 * wrin + 0.12 * th.height * (0.6 + 0.4 * th.up) + 0.05 * fuzz))
