class_name Skill
extends Resource

## Display name
@export var name: String = ""

## Base damage per hit
@export var damage: int = 0

## Damage type
@export var type: String = "NO TYPE"

## Target pattern
@export var target: String = "single"

## Hit count bounds
@export var min_hits: int = 1
@export var max_hits: int = 1

## Cooldown in turns
@export var cooldown: int = 1

## Short description
@export var description: String = ""
