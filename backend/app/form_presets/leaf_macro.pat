# A green leaf up close, 6 cm across: midrib, paired side veins and a net of finer ones, waxy between, light coming through
age  = 0.25        # yellowing between the veins
@pixel(units=6, out="rib vein lift")
def veins(x, y):
    px = x - 3
    a = abs(px)
    rib = smoothstep(a, 0.16, 0.03)
    v = (y + 0.62 * a - 0.06 * a * a + 0.05 * noise(x, y, 0.8, 0.8, 3)) * 1.0
    f = abs(v - floor(v) - 0.5)
    side = smoothstep(f, 0.055 * (1.2 - a / 3.4), 0.01)
    return rib, side, smoothstep(f, 0.0, 0.5)
v    = veins()
n1   = worley(scale=26, bend=0.5, seed=1)
n2   = worley(scale=70, bend=0.5, seed=2)
net  = max((0.07 - n1.border).smoothstep(0, 0.05), 0.55 * (0.1 - n2.border).smoothstep(0, 0.08))
soft = fbm(freq=5, octaves=6, gain=0.6, seed=3)
cell = fbm(freq=128, octaves=3, gain=0.9, seed=4)
body = ramp(0.5 * soft + 0.3 * v.lift + 0.2 * cell, [(0.15, "#2c5a1c"), (0.5, "#4a7f2a"), (0.85, "#78a83f")])
body = mix(body, "#c2b548", (soft.smoothstep(0.5, 0.8) * v.lift) * age)
line = max(max(v.rib, 0.8 * v.vein), 0.4 * net)
material(relief=0.012, tile_size=0.06, base=surface(albedo=mix(body, "#b3cf86", line * 0.75), roughness=0.34 + 0.14 * cell, height=0.45 + 0.25 * v.lift * (1 - v.vein) + 0.08 * n1.border.smoothstep(0, 0.4) + 0.2 * v.rib - 0.12 * v.vein - 0.05 * net))
