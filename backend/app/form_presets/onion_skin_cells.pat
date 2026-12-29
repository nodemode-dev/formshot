# Onion skin cells, 1 mm across: brick-long clear cells under the microscope, thin double walls and one stained nucleus in each
stain = 0.55       # strength of the stain
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=8, out="d id nuc body2")
def brickwork(x, y):
    px = x + 0.25 * noise(x, y, 4, 4, 6001) + 0.12 * noise(x, y, 1.4, 1.4, 6002)
    py = y + 0.35 * noise(x, y, 4, 4, 6003) + 0.1 * noise(x, y, 1.5, 1.5, 6004)
    j = floor(py)
    b = (j + 16) % 8
    t = px / 2.6667 + rnd(b, 0, 6005) * 3
    i = floor(t)
    a = (i + 15) % 3
    c0, c1 = 0.4 * (rnd(a, b, 6006) - 0.5), 0.4 * (rnd((a + 1) % 3, b, 6006) - 0.5)
    f0 = t - i
    sl = 0.16 * (py - j - 0.5) * (1 if rnd(a, b, 6007) < 0.5 else -1)
    if f0 < c0 + sl:
        i -= 1
    elif f0 > 1 + c1 + sl:
        i += 1
    a = (i + 15) % 3
    l0, l1 = i + 0.4 * (rnd(a, b, 6006) - 0.5) + sl, i + 1 + 0.4 * (rnd((a + 1) % 3, b, 6006) - 0.5) + sl
    ex = min(t - l0, l1 - t) * 2.6667
    ey = min(py - j, 1 - py + j)
    d = min(ex, ey) if min(ex, ey) > 0.18 else 0.18 - hypot(max(0.18 - ex, 0), max(0.18 - ey, 0))
    cx = l0 + (l1 - l0) * (0.2 + 0.6 * rnd(a, b, 6008))
    ny = j + (0.27 if rnd(a, b, 6009) < 0.5 else 0.73)
    r = hypot((t - cx) * 2.6667 / 0.24, (py - ny) / 0.17)
    core = hypot((t - cx) * 2.6667 / 0.24 - 0.2, (py - ny) / 0.17 + 0.1)
    return d, 1 + a + 3 * b, smoothstep(r, 1.0, 0.85) + smoothstep(core, 0.34, 0.24), r
f    = brickwork()
r    = tile_random(f.id, seed=6011).value
gran = fbm(freq=50, octaves=5, gain=0.72, seed=6012)
soft = fbm(freq=4, octaves=5, seed=6013)
dots = scatter(count=900, shape="disc", size=0.004, scale=(0.3, 1), seed=6014)
wall = f.d.smoothstep(0.075, 0.03)
mid  = f.d.smoothstep(0.018, 0.0)
film = f.d.smoothstep(0.2, 0.08) * (1 - wall)
clear = mix(mix("#dfe3c9", "#d9c9d6", stain), mix("#c9d6a4", "#c49ac0", stain), 0.45 * r + 0.35 * gran + 0.3 * film)
col  = mix(clear, mix("#8a9a5a", "#7a3f86", stain), wall * 0.8)
col  = mix(mix(col, "#e6dfe0", mid * 0.5), mix("#a08a3c", "#8a2f78", stain), f.nuc.clamp() * 0.75)
col  = mix(mix(col, "#4b1f50", (f.nuc - 1).clamp()), "#7a4a86", dots.height * 0.35)
material(relief=0.018 * (0.5 + depth), tile_size=0.001, base=surface(albedo=col, roughness=0.22 + 0.25 * gran + 0.12 * wall, height=0.3 + 0.35 * wall - 0.12 * mid + 0.22 * f.nuc.clamp() + 0.12 * soft + 0.05 * gran))
