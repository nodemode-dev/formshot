# Sourdough crust, scored, 22 cm across: dark blistered loaf dusted with basket rings of flour, leaf cuts sprung open to the pale crumb
flour = 0.6        # flour from the proving basket
depth = 0.5        # depth of the relief
@pixel(units=2, out="cut lip ring")
def score(x, y):
    c, lp = 0, 0
    for k in range(2):
        yy = y - 0.5 - k
        yy -= 2 * round(yy / 2)
        xx = x if k == 0 else x + 1
        xx -= 2 * round(xx / 2)
        d = abs(yy - 0.05 * sin(3.1416 * x)) - 0.05 - 0.012 * noise(x, y, 0.2, 0.2, 878)
        c = max(c, smoothstep(d, 0.012, -0.012))
        lp = max(lp, smoothstep(abs(d - 0.02), 0.04, 0))
        for s in (-1, 1):
            u = x + 0.42 * abs(yy)
            i = floor(u * 4)
            f = (u * 4 - i - 0.5) / 4
            g = clamp((abs(yy) - 0.1) / 0.28, 0, 1)
            w = 0.03 * sin(3.1416 * g)
            e = abs(f) - w
            if (yy * s) > 0:
                c = max(c, smoothstep(e, 0.008, -0.008) * (w > 0.002))
                lp = max(lp, smoothstep(abs(e - 0.012), 0.022, 0) * (w > 0.002))
    r = y * 9 + 0.12 * noise(x, y, 0.5, 0.5, 888)
    return c, lp, 0.5 + 0.5 * cos(6.2832 * r)
s    = score()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=898)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=908)
blis = scatter(count=900, size=0.009, scale=(0.15, 1), softness=1, evenness=0.2, outline="natural", seed=918)
crumb = fbm(freq=45, octaves=5, gain=0.78, seed=928)
crust = ramp(0.7 * soft + 0.35 * s.lip + 0.2 * blis.height, [(0.15, "#c07a35"), (0.45, "#8f4d1f"), (0.75, "#643214"), (1, "#40200f")])
dust = (s.ring.pow(1.5) * 0.6 + 0.5 * soft + 0.3 * fine - 0.98 + 0.5 * flour).smoothstep(0, 0.3) * (1 - s.cut) * (1 - 0.6 * s.lip)
material(relief=0.03, tile_size=0.22, base=surface(albedo=mix(mix(crust, "#eee4d2", dust * 0.85), mix("#c9924e", "#ecd3a0", crumb), s.cut),
    roughness=0.55 + 0.35 * max(dust, s.cut), height=(0.4 * soft + 0.28 * s.lip - 0.25 * s.cut + 0.1 * crumb * s.cut + 0.1 * blis.height + 0.05 * dust + 0.3) * (0.4 + 1.2 * depth)))
