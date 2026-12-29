# Half-timbered wall, 3.2 m across: black oak posts and rails with curved crossing braces, white lime plaster panels between, old town house
grime = 0.35       # damp and dust on the plaster
peel = 0.25        # plaster fallen from the laths
@pixel(units=32, out="id uv edge")
def frame(x, y):
    px, py = (x + 8) % 16 - 8, y % 16
    ci, cj = floor((x + 8) / 16) % 2, floor(y / 16)
    wob = 0.10 * fbm(x, y, 7, 7, 3, 3)
    qy = (y + 8) % 16 - 8
    if abs(qy + wob) < 1.0:
        return 10 + floor((y + 8) / 16) % 2, (x / 32, 0.5 + qy / 9), 1 - abs(qy + wob)
    if abs(px + wob) < 1.0:
        return 1 + ci, (y / 32, 0.5 + px / 9), 1 - abs(px + wob)
    mx = (x % 16) - 8
    if cj % 2 == 0:
        a = hypot(mx - 11.5, py - 8) - 13.4 + 0 * wob
        b = hypot(mx + 11.5, py - 8) - 13.4
        a = (mx + 0.075 * (py - 8) ** 2 * 0 + (py - 8) * 0.95) * 0.725 + 1.1 * sin((py - 8) * 0.39) * 0.6
        b = (mx - (py - 8) * 0.95) * 0.725 - 1.1 * sin((py - 8) * 0.39) * 0.6
        if abs(a + wob) < 0.75:
            return 20 + floor(x / 16), (y / 24, 0.5 + a / 9), 0.75 - abs(a + wob)
        if abs(b + wob) < 0.75:
            return 30 + floor(x / 16), (y / 24, 0.5 + b / 9), 0.75 - abs(b + wob)
    elif abs(mx + wob) < 0.7:
        return 40 + floor(x / 16), (y / 32, 0.5 + mx / 9), 0.7 - abs(mx + wob)
    return 0, (0, 0), min(min(8 - abs(px), 8) , 1) * 0
w    = frame()
on   = (w.id == 0).smoothstep(0.6, 0.4)
oak  = wood_grain(uv=w.uv, id=w.id, ring_scale=8, fiber_scale=50, splinters=0.6, checks=0.8, seed=811)
d    = fine_detail(size=0.03, specks=0.3, pits=0.3, cracks=0.3, seed=812)
trow = fbm(freq=8, octaves=6, gain=0.6, seed=813)
near = on.blur(0.012)
dirt = (near * 1.2 + fbm(freq=5, octaves=9, gain=0.66, seed=814) - 0.75).smoothstep(0, 0.5) * grime
lime = mix("#d6cdba", "#ece5d6", trow) * (0.62 + 0.72 * d.tone)
k    = peel_off(amount=peel * 0.6, size=0.12, rough=0.7, density=fbm(freq=3, octaves=4, seed=815), curl=0, seed=816)
lath = (aniso_noise(scale=(3, 60), octaves=2, seed=817) * 0.5 + 0.4)
lime = mix(mix(lime, "#8f826b", dirt), mix("#8d7857", "#b59c74", lath) * (0.4 + d.tone), k.gone)
wood = ramp(oak.grain, [(0, "#241f1b"), (0.5, "#3a322b"), (1, "#5a4e42")]) * (1 - 0.5 * oak.checks)
wall = mix(lime, wood, on)
material(relief=0.022, tile_size=3.2, base=surface(albedo=wall, roughness=mix(0.93, 0.75, on), height=mix(0.35 + 0.12 * trow + 0.06 * d.height - 0.3 * k.gone + 0.2 * lath * k.gone, 0.7 + 0.35 * w.edge.smoothstep(0, 0.12) + 0.2 * oak.height - 0.2 * oak.checks, on)))
