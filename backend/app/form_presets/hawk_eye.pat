# Hawk eye, 8 cm across: blue-grey silk: dead straight upright fibres broken by slanting faults, so the shine jumps in steps

faults = 0.6       # how far the pieces are shifted
@pixel(units=8, out="t who edge fib")
def hawk(x, y, k):
    s = x + y + 0.35 * noise(x, y, 4, 4, 3001)
    q = s * 0.75 + 0.22 * sin(6.2832 * s / 4)
    n = floor(q)
    f = q - n
    u = (n + 24) % 6
    t = y + 3.0 * k * (rnd(u, 0, 3002) - 0.5) + 0.12 * noise(x, y, 1.2, 1.2, 3003)
    return t, u + 1, min(f, 1 - f), noise(x, y, 0.035, 1.6, 3004) + 0.5 * noise(x + u, y, 0.09, 2.5, 3005)
h = hawk(k=faults)
@pixel(units=8, out="shine thin")
def gleam(x, y, t, who):
    return noise(who * 1.3, t, 8, 0.9, 3006), noise(x, t, 8, 0.18, 3007)
g = gleam(h.t, h.who)
d = fine_detail(size=0.012, specks=0.2, pits=0.03, seed=3008)
v = 0.5 + 0.52 * g.shine + 0.13 * g.thin + 0.1 * h.fib
stone = ramp(v, [(0.08, "#1f2830"), (0.3, "#33495c"), (0.5, "#4f7288"), (0.68, "#8fb0bd"), (0.82, "#d0dedd"), (0.95, "#6f8f9c")]) * (0.86 + 0.18 * h.fib)
stone = mix(stone, "#8a6a3c", 0.7 * (0.03 - h.edge).smoothstep(0, 0.02)) * (0.84 + 0.32 * d.tone)
material(relief=0.0004, tile_size=0.08, base=surface(albedo=stone, roughness=0.13 + 0.05 * h.fib, height=0.5 + 0.04 * h.fib + 0.04 * d.height))
