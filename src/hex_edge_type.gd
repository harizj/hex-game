class_name HexEdgeType

# How two neighbouring cells meet, by their difference in elevation
# (HexMetrics.get_edge_type). Drawn as a flat strip, terraces, or a cliff face.
# For movement, a slope is passable and a cliff is not.
enum { FLAT, SLOPE, CLIFF }
