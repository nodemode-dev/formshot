# Iroko, 1 m across: slats tilted like an open blind, yellow-brown with interlocked grain, under clear lacquer
grain = 0.6        # contrast of the grain
vary  = 0.5        # how much one piece differs from the next
wear  = 0.15        # worn and faded patches
@pixel(units=12, out="height id uv")
def lay(x, y):
    i = floor(x)
    a = x - i
    return (0.25 + 0.75 * a) * smoothstep(a, 0.0, 0.05) * smoothstep(1 - a, 0, 0.03), 1 + i, (a, y / 12)
t    = lay()
w    = wood_grain(uv=t.uv, id=t.id, ring_scale=7, ring_warp=0.35, fiber_scale=240, fiber_strength=0.55, knots=0.02, checks=0.03, direction="y", seed=5)
r, q = tile_random(t.id, seed=6).value, tile_random(t.id, seed=7).value
soft = fbm(freq=4, octaves=7, gain=0.63, seed=8).smoothstep(0.45, 0.75) * wear
line = (0.5 + (w.grain - 0.5) * (0.4 + grain)).clamp()
body = ramp(line, [(0.0, "#5f4220"), (0.33, "#7d5a2e"), (0.67, "#9a7440"), (1.0, "#b38e58")]) * (1 + vary * 0.5 * (r - 0.5)) * mix("#f3e4d3", "#ffffff", q)
body = mix(mix(body, "#5f4220", w.knots * 0.7), "#b38e58", soft * 0.5)
body = mix(body, "#2a2019", w.checks * 0.8)
face = t.height.smoothstep(0.05, 0.5)
material(relief=0.012, tile_size=1, base=surface(albedo=mix("#2d2d31", body, face), roughness=mix(0.9, 0.16 + 0.08 * (1 - line) + 0.25 * soft, face), height=0.75 * t.height + (0.12 * r + 0.12 * w.height) * face))
