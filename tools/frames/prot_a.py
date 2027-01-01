import prot
corner, top, bottom, edge_h, edge_v = [(lambda f: (lambda: f("a")))(getattr(prot, n)) for n in ("corner", "top", "bottom", "edge_h", "edge_v")]
