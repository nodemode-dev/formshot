# Moulded felt panel, 60 cm across: pressed grey wool felt with soft staggered domes and creased valleys, acoustic wall panel
pressed = 0.7      # height of the domes
@pixel(units=6, out="height id")
def domes(x, y):
    x, y = (x + 0.23) % 6, (y + 0.45) % 6
    v = floor(y)
    o = 0.5 * (v % 2)
    a, b = x - o - floor(x - o) - 0.5, y - v - 0.5
    s = abs(a) + abs(b) * 1.0
    q = max(1 - (a / 0.5) ** 2, 0) * max(1 - (b / 0.5) ** 2, 0)
    ridge = 0.35 * smoothstep(abs(a + 0.35 * b), 0.12, 0.0) * q
    return sqrt(q) * (0.72 + 0.28 * smoothstep(b, 0.5, -0.4)) + ridge * 0.6, 1 + floor(x - o) % 6 + 6 * v
d_   = domes()
mat_ = fbm(freq=30, octaves=6, gain=0.8, seed=411)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=412)
h1   = scratches(count=2200, length=(0.02, 0.09), width=0.0008, angle_spread=180, curve=1.0, seed=413)
h2   = scratches(count=1800, length=(0.02, 0.1), width=0.0008, angle_spread=180, curve=1.0, seed=414)
r    = tile_random(d_.id, seed=415).value
speck = fbm(freq=90, octaves=5, gain=0.95, seed=416)
wool = mix("#7c7d80", "#b9b8b5", (0.5 * speck + 0.35 * fuzz + 0.15 * mat_).smoothstep(0.25, 0.75)) * (0.72 + 0.28 * d_.height.smoothstep(0, 0.6) + 0.05 * r)
material(relief=0.05, tile_size=0.6, base=surface(albedo=mix(mix(wool, "#dcdad4", h1 * 0.4), "#4c4d52", h2 * 0.4), roughness=0.95, height=pressed * d_.height + 0.05 * mat_ + 0.03 * fuzz + 0.015 * h1))
