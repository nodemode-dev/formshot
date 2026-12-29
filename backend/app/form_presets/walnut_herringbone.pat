# Walnut herringbone, 1.2 m across: chocolate blocks with pale sapwood edges here and there, satin lacquer
sap = 0.3          # how many blocks carry pale sapwood
@pixel(units=20, out="height id uv edge")
def lay(x, y):
    i, j = floor(x), floor(y)
    k = (i - j) % 10
    if k < 5:
        a, b, s, t, o = x - i + k, y - j, i - k, j, 0
    else:
        a, b, s, t, o = y - j + 9 - k, x - i, i, j - 9 + k, 1
    e = min(min(a, 5 - a), min(b, 1 - b))
    return smoothstep(e, 0.012, 0.05), 1 + o + 2 * ((s + 20) % 20 + 20 * ((t + 20) % 20)), (a / 5, b), e
b    = lay()
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=8, ring_warp=0.45, fiber_scale=240, fiber_strength=0.5, knots=0.05, checks=0.02, seed=2)
r, s = tile_random(b.id, seed=3).value, tile_random(b.id, seed=4).value
wood = ramp(w.grain, [(0, "#3a241a"), (0.4, "#573829"), (0.75, "#71503a"), (1, "#8a664b")]) * (0.75 + 0.5 * r)
pale = (sap - s).smoothstep(0, 0.02) * (b.uv.y + 0.25 * w.grain).smoothstep(0.75, 0.95)
wood = mix(wood, "#b08c66", pale * 0.75)
material(relief=0.0012, tile_size=1.2, base=surface(albedo=mix("#1b120d", wood, b.height), roughness=0.3 + 0.1 * (1 - w.grain) + 0.3 * (1 - b.height), height=0.8 * b.height + 0.1 * r + 0.12 * w.height))
