# Sailcloth, 1.2 m across: crisp white panels lapped and sewn with zigzag stitches, faint square grid and stiff creases, one red draft stripe
used = 0.4         # creases and grey marks
@pixel(units=12, out="step zig stripe edge")
def sail(x, y):
    u = x + 0.12 * sin(6.2832 * y / 12)
    n = floor(u / 6)
    p = u - 6 * n
    z = 0
    for k in range(2):
        t = y * 7
        c = abs((t - floor(t)) * 2 - 1) - 0.5
        z = max(z, smoothstep(abs(p - 0.24 - 0.3 * k - 0.1 * c), 0.032, 0.015))
    st = (n % 2 == 1) * smoothstep(abs(p - 3.4), 0.16, 0.14)
    return smoothstep(p, 0, 0.03) * smoothstep(p, 0.86, 0.8), z, st, smoothstep(abs(p - 0.02), 0.05, 0) + smoothstep(abs(p - 0.83), 0.05, 0)
p    = sail()
f    = folded(count=(4, 4), fold=0.15, rumple=0.35, crumple=0.5, stiff=0.9, uneven=0.6, seed=571)
gx, gy = waves(shape="sine", freq=(64, 0)).smoothstep(0.86, 0.99), waves(shape="sine", freq=(0, 64)).smoothstep(0.86, 0.99)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=632)
soft = fbm(freq=4, octaves=7, gain=0.64, seed=200)
body = mix("#dfe1e0", "#eceeec", fine) * (0.95 + 0.06 * max(gx, gy))
body = mix(body, "#b23a35", p.stripe * 0.9)
body = mix(body, "#8f9290", (used * (0.7 * f.crease + 0.5 * soft.smoothstep(0.55, 0.8)) + 0.25 * p.edge).clamp() * 0.6)
body = mix(body, "#b9b6a8", p.zig)
material(relief=0.014, tile_size=1.2, base=surface(albedo=body, roughness=0.42 + 0.15 * fine + 0.15 * soft, height=0.75 * f.height + 0.05 * p.step + 0.03 * p.zig + 0.015 * max(gx, gy) + 0.01 * fine))
