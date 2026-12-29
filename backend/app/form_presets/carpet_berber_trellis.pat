# Berber trellis carpet, 40 cm across: level loop pile with a raised lattice of diamonds in thicker loops, undyed cream wool with grey flecks
flecked = 0.25     # share of grey loops
raised  = 0.6      # height of the lattice
@pixel(units=48, out="height id ply up")
def loops(x, y):
    best, me, pl, lift = 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 48, j % 48
            a, b = abs(u % 16 - 7.5), abs(v % 24 - 11.5)
            up = smoothstep(abs(a / 8 + b / 12 - 1), 0.2, 0.12)
            cx, cy = i + 0.5 + 0.2 * (rnd(u, v, 211) - 0.5), j + 0.5 + 0.2 * (rnd(u, v, 212) - 0.5)
            q = ((x - cx) / (0.55 + 0.1 * up)) ** 2 + ((y - cy) / (0.6 + 0.1 * up)) ** 2
            if q < 1:
                h = sqrt(1 - q) * (0.55 + 0.1 * rnd(u, v, 213)) + 0.4 * up
                if h > best:
                    best, me, pl, lift = h, 1 + u + 48 * v, sin(8 * (y - cy) + 7 * (x - cx)), up
    return best, me, pl, lift
l    = loops()
r, s = tile_random(l.id, seed=214).value, tile_random(l.id, seed=215).value
fuzz = fbm(freq=131, octaves=5, gain=1.0, seed=216)
wool = mix("#b7ab95", "#e6dcc8", 0.35 * r + 0.4 * fuzz + 0.2 * l.ply + 0.1)
wool = mix(wool, "#7f7a73", (flecked - s).smoothstep(0, 0.02) * (1 - l.up) * (0.5 + 0.5 * fuzz))
form = l.height - (0.4 - 0.4 * raised) * l.up
material(relief=0.03, tile_size=0.4, base=surface(albedo=wool * (0.35 + 0.65 * l.height.smoothstep(0.05, 0.65)), roughness=0.95, height=0.85 * form + 0.05 * l.ply + 0.06 * fuzz))
