class_name Item
extends Resource

## Represents an item the party can hold in one of the 5 item-bar slots.

## Unique id (e.g. "firebomb_i", "health_potion_i").
@export var id: String = ""

## Display name.
@export var name: String = "Unnamed Item"

## Short display abbreviation
@export var abbrev: String = "?"

## Full tooltip / shop description.
@export var description: String = ""

## Buy price in gold.
@export var price: int = 0

## Can the item be used during combat
@export var usable_in_battle: bool = false

## Kind of effect the item produces
@export var effect: String = "passive"

## Target type for active items
@export var target: String = "none"

## Scalar magnitude
@export var magnitude: int = 0
