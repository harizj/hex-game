class_name HexMapSettings
extends RefCounted

# What a new map is generated from

const MIN_WIDTH := 10
const MAX_WIDTH := 80
const MIN_HEIGHT := 10
const MAX_HEIGHT := 60

var width := 40
var height := 30
# Generation is repeatable from the seed
var map_seed := 0
# Share of tiles under water
var water := 0.35
# Share of land tiles with mountains, and of the rest with forest
var mountains := 0.08
var forests := 0.25
# Rivers to try to place; fewer may fit
var rivers := 12
