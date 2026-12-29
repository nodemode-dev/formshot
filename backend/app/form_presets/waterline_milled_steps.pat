# Waterline-milled steps, 20 cm across: an aluminium relief roughed out in level terraces like a contour map, cutter lines round every step
wear = 0.3         # rubbed edges
hill = warp(fbm(freq=2, octaves=1, seed=798), amount=0.05, freq=3, octaves=1, seed=805).auto_levels()
@pixel(units=1, out="lev frac")
def form(x, y, f):
    q = f * 9
    return floor(q), q - floor(q)
m    = form(f=hill)
wall = m.frac.smoothstep(0, 0.12)
line = 0.5 + 0.5 * sin(m.frac * 6.2832 * 4)
tone = fract(m.lev * 0.37)
fine = fbm(freq=90, octaves=3, gain=0.9, seed=812)
lip  = (0.25 - m.frac).smoothstep(0, 0.1) * wall
material(relief=0.09, tile_size=0.2, base=surface(albedo=mix("#9da1a5", "#e0e2e3", 0.35 * line + 0.35 * tone + 0.15 * fine + wear * 0.5 * lip), metallic=1, roughness=0.24 + 0.14 * line + 0.12 * tone, height=(m.lev + wall) / 9 + 0.006 * line))
