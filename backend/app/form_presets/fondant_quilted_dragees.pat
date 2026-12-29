# Quilted fondant icing, 20 cm across: soft white sugar paste pressed into diamonds, a silver sugar ball on every crossing
plump = 0.6        # how padded it is
depth = 0.5        # depth of the relief
@pixel(units=5, out="pad pearl groove")
def quilt(x, y):
    u, v = x + y, x - y
    a, b = abs(u - floor(u) - 0.5), abs(v - floor(v) - 0.5)
    e = 0.5 - max(a, b)
    pu, pv = u - round(u), v - round(v)
    d = hypot(pu, pv) / 1.414 / 0.075
    st = smoothstep(e, 0.03, 0.008) * smoothstep(fract((u if a > b else v) * 14), 0.2, 0.4)
    return (1 - (2 * a) ** 2.4) ** 0.5 * (1 - (2 * b) ** 2.4) ** 0.5, sqrt(max(1 - d * d, 0)), st
p    = quilt()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=96)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=104)
on   = p.pearl.smoothstep(0.02, 0.2)
sugar = mix("#e4dedb", "#f0edea", 0.5 * soft + 0.3 * fine + 0.3 * p.pad)
near = on.blur(0.008) * (1 - on)
material(relief=0.02, tile_size=0.2, base=surface(albedo=mix(sugar * (1 - 0.18 * near) * (1 - 0.1 * p.groove), "#cfd0d2", on),
    roughness=mix(0.55 + 0.12 * fine, 0.16, on), height=((0.2 + 0.5 * plump) * p.pad - 0.1 * p.groove + 0.42 * p.pearl + 0.02 * soft) * (0.4 + 1.2 * depth), metallic=on))
