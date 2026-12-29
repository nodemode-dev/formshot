# Sheepskin, 40 cm across: deep curled locks of ivory wool, each split into fine crimped strands, honey-brown at the root
curl = 0.8         # how far the locks lean and curl
p    = pile(count=15, kind="cut", lean=curl, angle=240, stray=0.9, clump=0.9, splay=0.9, fibres=24, twist=0.9, uneven=0.8, seed=1)
r    = tile_random(p.id, seed=2).value
fine = fbm(freq=128, octaves=4, gain=1.0, seed=3)
wool = ramp(p.tone * 0.85 + 0.1 * fine + 0.08 * r, [(0, "#6b4f30"), (0.2, "#b3966b"), (0.45, "#e2d2b2"), (0.8, "#f7f0e0")])
material(relief=0.075, tile_size=0.4, base=surface(albedo=wool, roughness=0.92, height=p.height + 0.015 * fine))
