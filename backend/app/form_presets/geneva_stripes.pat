# Geneva stripes, 2 cm across: watch-plate decoration, broad stripes side by side, each ground in fine arcs that catch the light its own way
lines = 0.5        # depth of the ground arcs
@pixel(units=6, out="arc id tilt edge")
def form(x, y):
    c = x + y
    i = floor(c)
    u = c - i - 0.5
    o = (x - y) * 0.5
    t = (o + 0.75 * sqrt(1 - u * u * 1.6)) * 12
    return 0.5 + 0.5 * sin(6.2832 * t) + 0.25 * sin(6.2832 * t * 3), 1 + i % 6, u + 0.5, 0.5 - abs(u)
m    = form()
fine = fbm(freq=100, octaves=3, gain=0.9, seed=157)
dust = scatter(count=26, size=0.0035, scale=(0.3, 1), softness=1, seed=164)
gild = 0.0         # warm gilding instead of rhodium
col  = mix(mix("#a8abad", "#eceded", (0.35 * m.arc + 0.6 * m.tilt + 0.1 * fine).clamp()), mix("#c49a54", "#f2d79c", (0.35 * m.arc + 0.6 * m.tilt).clamp()), gild)
material(relief=0.02, tile_size=0.02, base=surface(albedo=col, metallic=1, roughness=0.13 + 0.16 * m.arc + 0.1 * (1 - m.tilt), height=0.22 * m.tilt + 0.06 * lines * m.arc + 0.05 * dust.height - 0.1 * (0.03 - m.edge).smoothstep(0, 0.03)))
