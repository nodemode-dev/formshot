# Quilted stainless steel, 50 cm across: puffed diamonds pressed into bright sheet with crisp creases, the wall of a diner or a coffee cart
puff = 0.6         # depth of the quilting
@pixel(units=6, out="height id crease")
def form(x, y):
    a, b = x + y, x - y
    i, j = floor(a), floor(b)
    u, v = a - i, b - j
    e = min(min(u, 1 - u), min(v, 1 - v))
    z = (4 * u * (1 - u)) ** 0.42 * (4 * v * (1 - v)) ** 0.42
    return z, 1 + i % 6 + 6 * (j % 6) , smoothstep(e, 0.05, 0)
m    = form()
r    = tile_random(m.id, seed=90).value
hair = scratches(count=1200, length=(0.02, 0.14), width=0.0006, angle_spread=180, curve=0.4, seed=97)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=104)
greasy = 0.3       # greasy film
film = soft.smoothstep(0.45, 0.7) * greasy
material(relief=0.05, tile_size=0.5, base=surface(albedo=mix(mix("#bfc3c6", "#eceded", 0.4 * soft + 0.2 * r + 0.4 * hair), "#8f9294", m.crease * 0.5), metallic=1, roughness=0.05 + 0.1 * hair + 0.25 * film + 0.1 * m.crease, height=puff * m.height + 0.02 * r))
