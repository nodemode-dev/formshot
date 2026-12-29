# Wenge, 1.4 m across: flat wide chevron floor blocks with a pale maple string on each side of the seams, almost black with fine brown lines, oiled
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.3        # worn and faded patches
@pixel(units=4, out="height id uv line")
def lay(x, y):
    c = floor(x)
    u = x - c
    s = u
    if c % 2 > 0.5:
        s = 1 - u
    v = (y + s * 0.4) * 5
    j = floor(v)
    f = v - j
    e = min(min(u, 1 - u), min(f, 1 - f) * 0.4)
    return smoothstep(e, 0.004, 0.004 + 0.012), 1 + c + 4 * ((j + 5 * 4) % (5 * 4)), (s, f), smoothstep(abs(min(u, 1 - u) - 0.07), 0.02, 0.016)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=5, ring_warp=0.35, fiber_scale=240, fiber_strength=0.8, knots=0.0, checks=0.03, seed=6)
r, q = tile_random(t.id, seed=7).value, tile_random(t.id, seed=8).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=9).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#2a1e19"), (0.33, "#3a2a22"), (0.67, "#4c392f"), (1.0, "#5f493c")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#2a1e19", w.knots * 0.7), "#5f493c", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
body = mix(body, mix("#d0b283", "#e2c99c", w.grain), t.line)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.0018, tile_size=1.4, base=surface(albedo=mix("#32261c", body, face), roughness=mix(0.9, 0.42 + 0.2 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
