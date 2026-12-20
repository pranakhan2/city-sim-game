## A snapshot of how life is going right now, for the household rules
## (node-free): each resident's happiness, how comfortable the home is,
## how many places in town there are to meet people, and how many beds.
##
## Built by [FamilyController] from the city ([CityMap]) and the home
## ([HomeStore]) every time rules are checked, or by hand in tests. The
## rules ([RelationshipRules], [HouseholdRules]) only read it, which keeps
## them free of scenes and autoloads.
class_name LifeContext
extends RefCounted

## Resident id -> happiness 0..100 (their need average).
var happiness: Dictionary = {}

## Average home comfort rating 0..1 (see [method HomeStore.get_comfort_score]).
var home_comfort: float = 0.0

## Road-connected buildings in town where neighbours gather.
var social_places: int = 0

## Name of one such place ("Corner Café"), for friendly hints ("" if none).
var meeting_place_name: String = ""

## How many people the home's beds sleep (data/family.json "sleeping_places").
var sleeping_places: int = 0


## Happiness of [param resident_id] (0 if unknown).
func get_happiness(resident_id: String) -> float:
	return float(happiness.get(resident_id, 0.0))
