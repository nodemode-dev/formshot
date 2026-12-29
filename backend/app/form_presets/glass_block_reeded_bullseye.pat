# Reeded and bullseye glass block, 60 cm across: glass bricks with rings round a lens and with straight ribs by turns, art deco stair window, smoky aqua, dark joints
flute = 0.6        # depth of the ribs
dust = 0.3         # dust on the glass
@pixel(units=4, out="edge id s t")
def lay(x, y):
    x, y = (x + 0.25) % 4, (y + 0.25) % 4
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    s, t = px, py
    if (i + j) % 2 == 1:
        s = max(hypot(px, py), 0.10)
    elif j % 2 == 1:
        s, t = py, px
    return -box(px, py, 0.48, 0.48, 0.03), 1 + i + 4 * j, s, t
w    = lay()
rib  = (w.s * 10 + 0.5).fract()
bow  = (4 * rib * (1 - rib)).pow(0.5)
own  = tile_random(w.id, seed=911).value
on   = w.edge.smoothstep(0, 0.012)
pane = w.edge.smoothstep(0.06, 0.075)
soft = fbm(freq=5, octaves=7, gain=0.62, seed=912)
light = (0.5 * rib + 0.3 * soft + 0.3 * own).clamp()
glass = ramp(light, [(0, "#4e6a70"), (0.35, "#86a3a6"), (0.7, "#b8cccb"), (1, "#e4ece8")])
glass = mix(mix("#a9c9c8", "#6d979b", w.edge.smoothstep(0.0, 0.05)), glass, pane)
d    = fine_detail(size=0.02, specks=0.4, pits=0.3, seed=913)
glass = mix(glass, "#b5b1a5", dust * 0.5 * soft.smoothstep(0.45, 0.8))
lime = mix("#46474a", "#5e5e5e", d.tone)
material(relief=0.02, tile_size=0.6, base=surface(albedo=mix(lime, glass, on), roughness=mix(0.92, 0.1 + 0.2 * dust * soft, on), height=mix(0.2 + 0.05 * d.height, 0.6 + 0.12 * w.edge.smoothstep(0, 0.04) + pane * (0.55 * flute * bow - 0.12), on)))
