# Flinque enamel, blue, 6 cm across: deep transparent blue over engine-turned silver, waved rays bursting from each centre and flashing as it turns
depth = 0.5        # depth of the turning
@pixel(units=2, out="ray ring edge bead")
def form(x, y):
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    r, t = hypot(a, b), atan2(b, a) / 6.2832
    w = t * 48 + 0.9 * sin(r * 60)
    e = 0.46 - r
    return 0.5 + 0.5 * cos(6.2832 * w), 0.5 + 0.5 * cos(r * 60), e, hypot((fract(t * 72) - 0.5) * r * 6.2832 / 72, r - 0.475)
m    = form()
inside = m.edge.smoothstep(0, 0.006)
fine = fbm(freq=100, octaves=3, gain=0.9, seed=123)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=130)
@pixel(units=2, out="line")
def ground(x, y):
    p, q = 0.5 - abs(x - floor(x) - 0.5), 0.5 - abs(y - floor(y) - 0.5)
    return 0.5 + 0.5 * cos(hypot(p, q) * 150)
gr   = ground()
bead = (0.0165 - m.bead).smoothstep(0, 0.006)
blue = ramp((0.6 * m.ray + 0.35 * m.ring + 0.1 * soft).clamp(), ["#5a7ccc", "#6f9fe4", "#b4d6f8"])
material(relief=0.012, tile_size=0.06, base=surface(albedo=mix(mix(mix("#c79f4c", "#efd18a", gr), blue, inside), "#f3d998", bead), metallic=1, roughness=mix(0.2 + 0.1 * gr, 0.07 + 0.05 * m.ray, inside) + 0.03 * fine, height=mix(0.4 + 0.1 * gr, 0.36 + 0.12 * depth * m.ray, inside) + 0.5 * bead))
