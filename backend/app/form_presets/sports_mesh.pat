# Athletic mesh, 6 cm across: shiny team-shirt cloth with rows of small oval holes, fine upright ribs, cobalt blue
sheen = 0.6        # silkiness of the yarn
@pixel(units=16, out="hole ed")
def oval(x, y):
    j = floor(y)
    u = x - 0.5 * (j % 2)
    px, py = u - floor(u) - 0.5, y - j - 0.5
    r = hypot(px / 0.19, py / 0.3)
    return smoothstep(r, 0.9, 1.05), smoothstep(r, 1.9, 1.0)
o    = oval()
@pixel(units=96, out="t")
def rib(x, y):
    a = x - floor(x) - 0.5
    v = y + abs(a) * 1.2
    b = v - floor(v) - 0.5
    return sqrt(max(1 - (a / 0.56) ** 2, 0)) * (0.55 + 0.45 * sqrt(max(1 - (b / 0.56) ** 2, 0)))
k    = rib()
fine = fbm(freq=128, octaves=4, gain=1.0, seed=52)
soft = warp(waves(shape="sine", freq=(1, 1)), amount=0.1, freq=2, octaves=2, seed=127)
body = mix("#1c3d96", "#4f7fe0", (0.6 * k.t + 0.2 * fine + 0.2 * soft).clamp()) * (1 - 0.18 * o.ed * o.hole)
material(relief=0.009, tile_size=0.06, base=surface(albedo=mix("#20232c", body, o.hole), roughness=0.62 - 0.3 * sheen + 0.2 * fine, height=o.hole * (0.4 + 0.22 * k.t + 0.25 * soft + 0.12 * o.ed), opacity=o.hole))
