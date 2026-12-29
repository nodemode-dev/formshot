# Pommele sapele, 40 cm across: raindrop figure, round blisters crowded over red-brown wood as if it had rained on it
drops = 0.6  # how the drops stand out
a    = worley(scale=24, bend=0.25, jitter=0.85, seed=2518)
b    = worley(scale=50, bend=0.3, seed=4492)
drop = (1 - a.f1 * 1.25).clamp().blur(0.002)
tiny = (1 - b.f1 * 1.3).clamp()
h_   = 0.8 * drop + 0.2 * tiny
lit  = ((offset(h_, shift=(0.003, 0.004)) - offset(h_, shift=(-0.003, -0.004))) * 1.6 + 0.5).clamp()
fib  = warp(aniso_noise(scale=(260, 6), octaves=4, gain=0.7, seed=5402), by_slope=drop, amount=0.012)
pore = scratches(count=5000, length=(0.003, 0.012), width=0.0007, angle=90, angle_spread=10, seed=7487)
t    = (0.5 + (lit - 0.5) * (0.4 + 1.1 * drops) + 0.3 * (fib - 0.5) + 0.2 * (drop - 0.4)).clamp()
wood = mix(ramp(t, [(0.05, "#4f2012"), (0.4, "#87401f"), (0.65, "#b1653a"), (0.95, "#d79966")]), "#38150c", pore * 0.4)
material(relief=0.0016, tile_size=0.4, base=surface(albedo=wood, roughness=0.15 + 0.12 * (1 - lit), height=0.4 + 0.35 * h_ + 0.05 * fib))
