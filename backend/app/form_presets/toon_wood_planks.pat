# Toon planks, 1.6 m across: fat bevelled boards with carved grain lines, big round knots, nicks and nail heads
bold = 0.6         # boldness of the grain lines
b    = planks(count=(1, 5), joints=False, gap=0.008, bevel=0.016, height_var=0.2, wear=0.35, seed=1)
@pixel(units=5, out="grain knot nail")
def carve(x, y):
    yy = y - 0.5
    j = floor(yy)
    jj = (j + 5) % 5
    f = yy - j - 0.5
    kx = 5 * rnd(jj, 1, 2)
    dx = x - kx
    dx -= 5 * round(dx / 5)
    dy = f - 0.25 * (rnd(jj, 2, 2) - 0.5)
    r = hypot(dx * 0.6, dy)
    pull = 0.16 * exp(-(dx * dx) / 0.35) * sign(dy) * exp(-abs(dy) * 3)
    v = (f - pull) * 5 + 0.35 * noise(x, y, 2.5, 0.6, 3 + jj)
    g = smoothstep(abs(v - floor(v) - 0.5), 0.1, 0.03) * smoothstep(noise(x, y, 1.3, 0.25, 9), -0.35, 0.1)
    k = smoothstep(r, 0.13, 0.115)
    rg = smoothstep(abs(r - 0.075), 0.02, 0.008)
    n = 0
    for sx in (0.35, 4.65):
        n = max(n, smoothstep(hypot(x - sx, abs(f) - 0.28), 0.05, 0.04))
    return g * (1 - smoothstep(r, 0.16, 0.13)), k * (1 - 0.7 * rg), n
c    = carve()
r    = tile_random(b.id, seed=2).value
soft = fbm(freq=6, octaves=3, gain=0.45, seed=3)
wood = ramp(r, [(0, "#b9793f"), (0.35, "#c98b4c"), (0.7, "#a8683a")], interpolation="constant")
wood = mix(wood * 0.92, wood * 1.12, soft.smoothstep(0.46, 0.54))
wood = mix(mix(wood, "#7a4626", max(c.grain * bold, c.knot * 0.75)), "#5b3320", b.edge.smoothstep(0.55, 0.9))
wood = mix(wood, "#e8b97a", (b.edge.smoothstep(0.02, 0.1) * (1 - b.edge.smoothstep(0.2, 0.35))) * 0.6)
material(relief=0.022, tile_size=1.6, base=surface(albedo=mix(wood, "#8a8f96", c.nail), roughness=0.75 - 0.25 * c.nail, height=0.8 * b.height - 0.16 * bold * c.grain - 0.08 * c.knot + 0.14 * c.nail))
