# Tenmoku glaze, 14 cm across: black-brown iron glaze streaked with rust and gold like hare fur, breaking to amber on throwing ridges
fur  = 0.8         # strength of the streaks
gloss = 0.5        # how glossy it is
@pixel(units=1, out="rib")
def thrown(x, y):
    v = y * 7 + 0.35 * sin(6.2832 * x + 1) + 0.12 * noise(x, y, 0.3, 0.1, 827)
    f = v - floor(v)
    return smoothstep(f, 0.0, 0.7) * smoothstep(f, 1.0, 0.82)
p    = thrown()
a    = warp(aniso_noise(scale=(130, 5), octaves=4, gain=0.75, seed=836), amount=0.012, freq=6, octaves=2, seed=844)
b    = warp(aniso_noise(scale=(48, 3), octaves=3, gain=0.6, seed=855), amount=0.02, freq=5, octaves=2, seed=862)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=871)
ridge = p.rib.smoothstep(0.9, 1)
st   = (0.7 * a + 0.5 * b + 0.12 * p.rib - 0.84 + 0.35 * fur).smoothstep(0, 0.4)
material(relief=0.006, tile_size=0.14, base=surface(albedo=mix(ramp(st, [(0, "#33241f"), (0.3, "#4f2a1b"), (0.6, "#87461c"), (0.85, "#b9792f"), (1, "#d8a75a")]), "#a9612a", ridge * 0.75),
    roughness=((0.08 + 0.18 * st) * (1.5 - gloss)).clamp(0.02, 1), height=0.75 * p.rib + 0.1 * soft + 0.05 * a))
