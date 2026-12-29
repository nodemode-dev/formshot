# Sports hall lines, 6 m across: court markings crossing on a varnished maple floor, red, blue, white and yellow bands, arcs, sole scuffs
scuffs = 0.4       # black marks from soles
b    = planks(count=(3, 40), length_var=0.6, gap=0.0006, bevel=0.0004, height_var=0.1, wear=0.05, seed=333)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=6, fiber_scale=60, splinters=0.05, knots=0, checks=0, seed=340)
@pixel(units=12, out="line_color on")
def form(x, y):
    c, o = (0, 0, 0), 0
    d1 = abs(y - 3.0)
    d2 = abs(x - 8.3)
    r1 = abs(hypot(x - 8.3, y - 3.0) - 2.3)
    r2 = abs(hypot(x - 2.6, y - 9.0) - 1.7)
    d3 = abs(x - 2.6)
    d4 = abs(y - 9.0)
    d5 = abs((y - 6.3) + 0 * x)
    if d5 < 0.13:
        c, o = "#d9b13a", 1
    if d3 < 0.13 or d4 < 0.13:
        c, o = "#2e5fa8", 1
    if r2 < 0.13:
        c, o = "#2e5fa8", 1
    if r1 < 0.16 or d1 < 0.16:
        c, o = "#e9e6da", 1
    if d2 < 0.16:
        c, o = "#b8332c", 1
    return c, o
m    = form()
r    = tile_random(b.id, seed=347).value
wood = mix(ramp(w.grain, ["#c89a62", "#e0ba84"]), "#b98a54", 0.5 * r) * (1 - 0.6 * b.gap)
mark = scratches(count=int(10 + 70 * scuffs), bundle_size=3, bundle_width=0.006, length=(0.01, 0.06), width=0.0025, angle_spread=180, curve=0.6, profile="round", seed=354)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=361)
material(relief=0.0006, tile_size=6, base=surface(albedo=mix(mix(wood, m.line_color * (0.93 + 0.1 * soft), m.on * 0.95), "#35302c", (mark * 0.75).clamp()), metallic=0, roughness=0.16 + 0.12 * soft + 0.2 * mark, height=0.7 * b.height + 0.03 * w.height + 0.08 * m.on))
