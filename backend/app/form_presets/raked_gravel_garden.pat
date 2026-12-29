# Raked gravel garden, 3 m across: pale dry-garden gravel combed in long lines, rings drawn round mossy stones
comb = 0.6         # depth of the raked lines
stones = [(0.27, 0.3, 0.075, 1.3), (0.42, 0.37, 0.042, 0.9), (0.76, 0.74, 0.095, 1.1), (0.18, 0.82, 0.05, 1.2)]
@pixel(units=1, out="line rock near")
def garden(x, y):
    best, h, pr = 9, 0, 0
    for i, (cx, cy, rad, asp) in enumerate(stones):
        dx, dy = x - cx, y - cy
        dx -= round(dx)
        dy -= round(dy)
        d = hypot(dx, dy * asp) - rad
        e = d + 0.012 * fbm(x, y, 0.09, 0.09, 211 + i, 5)
        h = max(h, smoothstep(e, 0, -0.05) ** 0.6 * (0.7 + 3 * rad))
        best = min(best, d)
    ring = smoothstep(best, 0.1, 0.095)
    wob = 0.002 * noise(x, y, 0.2, 0.2, 215)
    a = (best + wob) / 0.0165 if best < 0.0975 else (y + wob) * 60
    return 0.5 + 0.5 * cos(6.2832 * a), h, smoothstep(best, 0.02, 0)
g    = garden()
grit = rocks(size=0.0055, smallest=0.0025, large=0.6, amount=1, patchy=0, chunky=0.7, rough=0.3, rounding=0.3, seed=216)
q    = tile_random(grit.id, seed=217).value
d    = fine_detail(size=0.03, specks=0.5, pits=0.4, cracks=0.3, seed=218)
on   = g.rock.smoothstep(0.01, 0.05)
moss = (fbm(freq=12, octaves=7, gain=0.66, seed=219) + 0.45 * g.near * (1 - g.rock) - 0.6).smoothstep(0, 0.08)
peb  = ramp(q, ["#c9c4b8", "#dcd7cb", "#b3aca0", "#e6e2d8"]) * (0.72 + 0.3 * g.line + 0.2 * grit.height)
rock = mix(mix("#6b6c69", "#8f8f89", d.tint) * (0.5 + d.tone), "#5f7034", moss * on)
h    = mix(0.16 * comb * g.line + 0.07 * grit.height, 0.2 + 0.9 * g.rock + 0.08 * d.height, on)
material(relief=0.075, tile_size=3, base=surface(albedo=mix(peb, rock, on), roughness=0.92, height=h))
