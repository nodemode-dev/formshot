# Bee's wing satinwood, 40 cm across: golden veneer with a tight broken mottle that shimmers crosswise like an insect wing
mottle= 0.6  # strength of the mottle
@pixel(units=1, out="cell")
def wing(x, y):
    q = x * 18 + 0.5 * noise(x, y, 0.12, 0.4, 711)
    c = floor(q)
    p = y * 36 + 8 * rnd(c % 18, 1, 712) + 0.8 * noise(x, y, 0.02, 0.05, 713) + 2 * noise(x, y, 0.3, 0.3, 714)
    s = 0.5 + 0.5 * sin(p * 6.28319 / 2)
    return clamp(s * (0.5 + 0.6 * noise(x, y, 0.08, 0.08, 715) + 0.5 * rnd(c % 18, floor(p / 2), 716)), 0, 1)
cell = wing().cell.blur(0.0012)
fib  = aniso_noise(scale=(280, 5), octaves=4, gain=0.7, seed=3541)
rib  = warp(aniso_noise(scale=(14, 1), octaves=2, seed=1035), amount=0.02, freq=3, seed=1521)
t    = (0.3 * fib + 0.3 * rib + 0.75 * mottle * cell + 0.05).clamp()
wood = ramp(t, [(0.1, "#a9742e"), (0.4, "#cf9c47"), (0.7, "#e8c274"), (1, "#f0dba0")])
material(relief=0.0006, tile_size=0.4, base=surface(albedo=wood, roughness=0.26 - 0.14 * cell * mottle + 0.06 * fib, height=0.5 + 0.16 * cell * mottle + 0.05 * fib))
