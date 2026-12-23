## Turns the household into words for the UI (node-free): card titles and
## life lines, relationship lines, People panel rows, the neighbour card,
## the family tree, the moment cards (wedding, child, farewell...), toasts
## and the household's "next goal".
##
## [FamilyController] owns one and hands its results to the display-only
## UI in ui/family/. Keeping the wording here, away from the nodes, keeps
## the controller about behaviour and makes the texts easy to review: they
## always use the person's own pronouns, say "partner" / "spouse", and
## never assume who may love or marry whom.
class_name HouseholdPresenter
extends RefCounted

## Life line on member cards: "Adult, 34  ·  she/her".
const LIFE_LINE: String = "%s, %d  ·  %s"
const TITLE_TRAIT: String = "%s: %s"
const PARENTS_LINE: String = "Parents: %s"
const PARENT_LINE: String = "Parent: %s"
const CHILDREN_LINE: String = "Children: %s"
const NO_RELATIONS: String = "{name} hasn't met anyone in town yet."
const NEIGHBOUR_SUBTITLE: String = "%s  ·  %s"
## Interaction id (data/family.json) -> icon.
const INTERACTION_ICONS: Dictionary = {"chat": "chat", "gift": "gift", "hang_out": "fun", "date": "heart"}
const WITH_TEXT: String = "With: %s"
const PEOPLE_TITLE: String = "%s's people"
const AT_PLACE: String = "at the %s"
const ON_THE_WAY: String = "heading to the %s"
const OUT_AND_ABOUT: String = "out and about"
const COOLDOWN_NOTE: String = "%ds"
const TREE_TITLE: String = "The %s family"
const HOUSEHOLD_TITLE: String = "The %s household"
const HOUSEHOLD_SUMMARY: String = "%d of %d residents  ·  Happiness %d%%  -  %s"
const ROW_NAME: String = "%s, %d"

## Family tree lines.
const TREE_AT_HOME: String = "Lives at home"
const TREE_MOVED_OUT: String = "Moved to their own place in town"
const TREE_MEMORIAL: String = "In loving memory - lived to %d"
const TREE_PARTNER: String = "partner of %s"
const TREE_PARENT_OF: String = "parent of %s"
const TREE_CHILD_OF: String = "child of %s"
const TREE_SEPARATOR: String = "  ·  "

## Next-goal chip texts.
const GOAL_NO_PLACE: String = "Build a café or park so {name} can meet the neighbours"
const GOAL_MEET: String = "{name} would love to meet someone - say hello to a new face at the {place}"
const GOAL_MEET_SOMEONE_NEW: String = "{name} might click with someone new - say hello at the {place}"
const GOAL_CHILD_READY: String = "Ready for a child? Open the family panel and choose Grow the family"
const GOAL_CHILD_BLOCKED: String = "{step} before a child can join"
const GOAL_FULL: String = "The home is full - happy days!"

## Moment cards.
const WEDDING_TITLE: String = "{name} and {other_name} are married!"
const WEDDING_TEXT: String = "A sunny little wedding at the {place}, with friends from all over town. Here's to a lifetime of happy days together."
const WEDDING_BUTTON: String = "Congratulations!"
const WEDDING_HOME: String = "home"
const CHILD_TITLE: String = "Welcome home, {name}!"
const CHILD_ADOPTED_TEXT: String = "{parents} welcomed {name} into the family. A cosy bed and lots of love are waiting."
const CHILD_BORN_TEXT: String = "{parents} have a new little one: {name}! The whole household is smitten."
const CHILD_BUTTON: String = "Welcome!"
const ADULT_TITLE: String = "{name} is all grown up!"
const ADULT_TEXT: String = "{They} can make {their} own friends now, find love and one day grow a family of {their} own."
const ELDER_TITLE: String = "{name} is an elder now"
const ELDER_TEXT: String = "Silver hair and a lifetime of stories - {they} still love{s} a stroll through town, just a little slower."
const GREW_UP_BUTTON: String = "Lovely"
const FAREWELL_TITLE: String = "Remembering {name}"
const FAREWELL_TEXT: String = "{name} passed away peacefully at {age}, in the town {they} helped build. {Their} story lives on in the family tree{keepsake}."
const FAREWELL_KEEPSAKE: String = " and in a keepsake at home"
const FAREWELL_BUTTON: String = "Goodbye, {name}"
const NEWCOMER_TITLE: String = "A newcomer moves into town"
const NEWCOMER_TEXT: String = "{full_name} has arrived to start a new chapter in the home and the town you built. The family tree keeps every story that came before."
const NEWCOMER_BUTTON: String = "Welcome, {name}"
const MOVED_IN_TITLE: String = "{other_name} moved in!"
const MOVED_IN_TEXT: String = "{name} and {other_name} share a home now. Two toothbrushes, one very happy household."
const MOVED_IN_BUTTON: String = "Lovely"

## Toasts.
const TOAST_MET: String = "{name} met {other_name}"
const TOAST_TEEN: String = "{name} is a teen now"
const TOAST_MOVED_OUT: String = "{name} moved to {their} own place in town - still family, always welcome"
const STAGE_TOASTS: Dictionary = {
	"friend": "{name} and {other_name} are friends now",
	"dating": "{name} and {other_name} are dating!",
	"partner": "{name} and {other_name} are partners",
}
## Portraits of those who left or passed away: faded clothes, silver hair.
const MEMORIAL_FADE: float = 0.4
const MEMORIAL_HAIR: Color = Color("#c9c6cf")
const NAME_SEPARATOR: String = ", "
const LAST_NAME_SEPARATOR: String = " and "

## Child flow texts.
const CHILD_FLOW_TITLE: String = "Grow the family"
const CHILD_FLOW_FOR_ONE: String = "For {name}"
const CHILD_FLOW_FOR_TWO: String = "For {name} and {other_name}"
const ADOPT_TITLE: String = "Adopt a child"
const ADOPT_TEXT: String = "Give a child a loving home - open to everyone, single or in a couple."
const BABY_TITLE: String = "Welcome a baby"
const BABY_TEXT: String = "For a couple living together."
const CHILD_TOO_DEAR: String = "Not enough supplies for the first months of care - play a mini-game to earn more"

var _life: HouseholdLife
var _logic: NeedsLogic


func _init(life: HouseholdLife, logic: NeedsLogic) -> void:
	_life = life
	_logic = logic


# --- Member card ----------------------------------------------------------------------

## "Maya Okafor".
func member_title(resident: Resident) -> String:
	return resident.get_full_name()


## "Foodie: Always thinking about the next bite."
func member_trait(resident: Resident) -> String:
	return TITLE_TRAIT % [resident.trait_name, resident.trait_description]


## "Adult, 34  ·  she/her".
func life_line(resident: Resident) -> String:
	return LIFE_LINE % [_life.stages.get_stage_name(resident.stage), _life.stages.get_age_years(resident), resident.get_pronoun_label()]


## The portrait of [param resident], with their hair as it is at their age.
func portrait(resident: Resident) -> Texture2D:
	return UiIcons.get_portrait(resident.colour, _life.stages.get_display_hair(resident), resident.has_long_hair())


## Everyone [param resident] knows, closest first, for the member card:
## [code]{"id", "name", "stage", "closeness": hearts 0..5, "portrait"}[/code].
func relationship_rows(resident: Resident) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var mine: Dictionary = _life.household.get_relationships_of(resident.id)
	for other_id: Variant in mine:
		var other: Resident = _life.household.get_person(String(other_id))
		if other == null:
			continue
		var stage: String = String(Dictionary(mine[other_id]).get("stage", ""))
		rows.append({"id": other.id, "name": other.first_name, "stage": _life.relationships.get_stage_name(stage),
			"closeness": closeness(stage), "portrait": portrait(other)})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["closeness"]) > int(b["closeness"]))
	return rows


## Hearts (0 to 5) for relationship stage [param stage].
func closeness(stage: String) -> int:
	return clampi(_life.relationships.get_stage_index(stage), 0, UiKit.MAX_HEARTS)


## Family lines for the member card (parents, children), or a note that
## they know nobody yet. Relationships are in [method relationship_rows].
func life_details(resident: Resident) -> PackedStringArray:
	var household: Household = _life.household
	var lines: PackedStringArray = []
	var parents: PackedStringArray = []
	for parent_id: String in resident.parent_ids:
		var parent_name: String = household.get_name_of(parent_id)
		if not parent_name.is_empty():
			parents.append(parent_name)
	if not parents.is_empty():
		lines.append((PARENT_LINE if parents.size() == 1 else PARENTS_LINE) % join_names(parents))
	var children: PackedStringArray = household.get_child_names(resident.id)
	if not children.is_empty():
		lines.append(CHILDREN_LINE % join_names(children))
	if household.get_relationships_of(resident.id).is_empty() and _life.stages.is_adult_stage(resident.stage):
		lines.append(resident.fill_text(NO_RELATIONS))
	return lines


# --- Family panel ------------------------------------------------------------------------

## Title of the family panel ("The Okafor household").
func household_title() -> String:
	return HOUSEHOLD_TITLE % _life.household.surname


## "2 of 6 residents  ·  Happiness 78% - Content".
func household_summary(happiness: float) -> String:
	return HOUSEHOLD_SUMMARY % [_life.household.members.size(), _life.rules.cap, roundi(happiness), _logic.mood_for_score(happiness)]


## Rows for [FamilyPanel]: one per resident.
func panel_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for member: Resident in _life.household.members:
		var lowest: String = _logic.lowest_need(member.needs)
		rows.append({
			"id": member.id,
			"name": ROW_NAME % [member.first_name, _life.stages.get_age_years(member)],
			"portrait": portrait(member),
			"mood": _logic.member_mood(member.needs),
			"lowest_need": lowest,
			"lowest_need_name": _logic.get_need_name(lowest),
			"lowest_value": float(member.needs.get(lowest, 0.0)),
		})
	return rows


# --- People ----------------------------------------------------------------------------------

## Data for [PersonCard] about [param other] as seen by [param actor].
## [param where] says where they are; [param switchable] whether another
## grown-up could socialise instead; [param following] the camera state.
func person_card_data(actor: Resident, other: Resident, context: LifeContext, where: String, switchable: bool, following: bool) -> Dictionary:
	var status: Dictionary = _life.get_status(actor.id, other.id, context)
	var met: bool = status.get("state") != RelationshipRules.STATE_NOT_MET
	var interactions: Array[Dictionary] = []
	var record: Dictionary = _life.household.get_relationship(actor.id, other.id)
	for interaction: Dictionary in _life.relationships.get_interactions():
		if not _life.relationships.is_interaction_offered(interaction, record):
			continue
		var left: float = _life.household.get_cooldown_left(actor.id, other.id, String(interaction.get("id", "")))
		interactions.append({
			"id": interaction.get("id", ""),
			"name": interaction.get("name", ""),
			"icon": String(INTERACTION_ICONS.get(interaction.get("id", ""), "chat")),
			"cost": interaction.get("cost", {}),
			"enabled": left <= 0.0 and Economy.can_afford(interaction.get("cost", {})),
			"note": COOLDOWN_NOTE % ceili(left) if left > 0.0 else "",
		})
	var missing: PackedStringArray = []
	for entry: Dictionary in status.get("missing", []):
		missing.append(String(entry.get("detail", "")))
	var state: String = String(status.get("state", ""))
	return {
		"title": other.get_full_name(),
		"subtitle": NEIGHBOUR_SUBTITLE % [other.get_pronoun_label(), where],
		"trait": member_trait(other),
		"portrait": portrait(other),
		"closeness": closeness(String(status.get("stage", ""))) if met else 0,
		"actor_text": WITH_TEXT % actor.first_name,
		"actor_switchable": switchable,
		"stage_name": String(status.get("stage_name", "")),
		"progress": float(status.get("progress", 0.0)) if met else 0.0,
		"hint": String(status.get("hint", "")),
		"missing": missing,
		"hello": not met,
		"hello_enabled": true,
		"interactions": interactions,
		"action": String(status.get("action", "")) if state == RelationshipRules.STATE_READY or state == RelationshipRules.STATE_BLOCKED else "",
		"action_enabled": state == RelationshipRules.STATE_READY,
		"following": following,
	}


## Rows for [PeoplePanel]: [code]{"known": [...], "new": [...]}[/code].
## Known: neighbours and housemates (a partner who moved in) [param actor]
## has a relationship with; new faces: neighbours not met yet.
## [param where_by_id] maps neighbour id -> where they are ("at the Café").
func people_rows(actor: Resident, context: LifeContext, where_by_id: Dictionary) -> Dictionary:
	var known: Array[Dictionary] = []
	var new_faces: Array[Dictionary] = []
	for other: Resident in _life.household.neighbours + _life.household.members:
		if other == actor:
			continue
		var status: Dictionary = _life.get_status(actor.id, other.id, context)
		if status.is_empty() or (status.get("state") == RelationshipRules.STATE_NOT_MET and _life.household.is_member(other.id)):
			continue
		if status.get("state") == RelationshipRules.STATE_NOT_MET:
			new_faces.append({"id": other.id, "name": other.first_name, "portrait": portrait(other), "where": String(where_by_id.get(other.id, OUT_AND_ABOUT))})
		else:
			known.append({"id": other.id, "name": other.first_name, "portrait": portrait(other),
				"stage_name": status.get("stage_name", ""), "progress": status.get("progress", 0.0),
				"closeness": closeness(String(status.get("stage", ""))),
				"stage_index": _life.relationships.get_stage_index(String(status.get("stage", ""))),
				"hint": status.get("hint", "")})
	known.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["stage_index"]) > int(b["stage_index"]))
	return {"known": known, "new": new_faces}


## "Maya's people".
func people_title(actor: Resident) -> String:
	return PEOPLE_TITLE % actor.first_name


## "at the Corner Café" / "heading to the Park" / "out and about".
static func describe_where(place_name: String, arrived: bool) -> String:
	if place_name.is_empty():
		return OUT_AND_ABOUT
	return (AT_PLACE if arrived else ON_THE_WAY) % place_name


# --- Next goal --------------------------------------------------------------------------------

## The household's suggestion for the next-goal chip ("" if nothing
## family-related needs doing), for [param actor] (a grown-up).
func next_goal(actor: Resident, context: LifeContext) -> String:
	if actor == null:
		return ""
	var place: String = context.meeting_place_name
	if context.social_places == 0:
		return actor.fill_text(GOAL_NO_PLACE)
	var best: Dictionary = {}
	var best_rank: int = -1
	var any_known: bool = false
	for other: Resident in _life.household.neighbours + _life.household.members:
		if other == actor:
			continue
		var status: Dictionary = _life.get_status(actor.id, other.id, context)
		var state: String = String(status.get("state", ""))
		if state == RelationshipRules.STATE_NOT_MET:
			continue
		any_known = true
		if state == RelationshipRules.STATE_FRIENDS or state == RelationshipRules.STATE_COMPLETE:
			continue
		var rank: int = _goal_rank(state) * 100 + _life.relationships.get_stage_index(String(status.get("stage", "")))
		if rank > best_rank:
			best_rank = rank
			best = status
	if not any_known:
		return actor.fill_text(GOAL_MEET, null, {"place": place.to_lower()})
	var child_goal: String = _child_goal(actor, context)
	if not best.is_empty() and best.get("state") == RelationshipRules.STATE_READY:
		return String(best["hint"])
	if not child_goal.is_empty():
		return child_goal
	if not best.is_empty():
		return String(best["hint"])
	if _life.rules.count_possible_partners(actor, _life.household) > 0 and _life.household.get_partner_id(actor.id, _life.relationships.get_stage_ids(), _life.relationships.dating_stage).is_empty():
		return actor.fill_text(GOAL_MEET_SOMEONE_NEW, null, {"place": place.to_lower()})
	return ""


## Suggests growing the family once a couple lives together (or a single
## grown-up has friends), with the first thing still missing.
func _child_goal(actor: Resident, context: LifeContext) -> String:
	if _life.household.get_child_names(actor.id).size() > 0:
		return ""
	var co_parent: Resident = _life.rules.get_co_parent(actor, _life.household)
	if co_parent == null:
		return ""
	if not _life.rules.has_space(_life.household.members.size()):
		return GOAL_FULL
	var status: Dictionary = _life.get_child_status(actor.id, HouseholdRules.ROUTE_ADOPT, context)
	if bool(status["ok"]):
		return GOAL_CHILD_READY
	var missing: Array = status["missing"]
	return actor.fill_text(GOAL_CHILD_BLOCKED, null, {"step": String(missing[0]["step"])}) if not missing.is_empty() else ""


func _goal_rank(state: String) -> int:
	match state:
		RelationshipRules.STATE_READY:
			return 3
		RelationshipRules.STATE_BLOCKED:
			return 2
	return 1


# --- Children ----------------------------------------------------------------------------------

## Data for [NewChildPanel] (without the name-suggestion callable).
func child_flow_data(parent: Resident, context: LifeContext) -> Dictionary:
	var adopt: Dictionary = _life.get_child_status(parent.id, HouseholdRules.ROUTE_ADOPT, context)
	var baby: Dictionary = _life.get_child_status(parent.id, HouseholdRules.ROUTE_BABY, context)
	var co_parent: Resident = adopt.get("co_parent")
	var cost: Dictionary = adopt.get("cost", {})
	if not Economy.can_afford(cost):
		# Shown under both routes; the panel's own cost row turns red too.
		for status: Dictionary in [adopt, baby]:
			var missing: Array = status["missing"]
			missing.append({"key": "cost", "step": CHILD_TOO_DEAR, "detail": CHILD_TOO_DEAR})
			status["ok"] = false
	var genders: Array[Dictionary] = []
	for entry: Variant in GameData.get_table(Resident.FAMILY_TABLE).get("genders", []):
		var pronouns: Dictionary = Dictionary(entry).get("pronouns", {})
		genders.append({"id": Dictionary(entry).get("id", ""), "label": "%s/%s" % [pronouns.get("they", ""), pronouns.get("them", "")]})
	return {
		"title": CHILD_FLOW_TITLE,
		"subtitle": parent.fill_text(CHILD_FLOW_FOR_TWO if co_parent != null else CHILD_FLOW_FOR_ONE, co_parent),
		"cost": adopt.get("cost", {}),
		"routes": [
			{"id": HouseholdRules.ROUTE_ADOPT, "title": ADOPT_TITLE, "description": ADOPT_TEXT, "ok": adopt["ok"], "missing": _details(adopt["missing"])},
			{"id": HouseholdRules.ROUTE_BABY, "title": BABY_TITLE, "description": BABY_TEXT, "ok": baby["ok"], "missing": _details(baby["missing"])},
		],
		"genders": genders,
	}


func _details(missing: Array) -> PackedStringArray:
	var lines: PackedStringArray = []
	for entry: Variant in missing:
		lines.append(String(Dictionary(entry).get("detail", "")))
	return lines


# --- Family tree -------------------------------------------------------------------------------

## Title of the tree ("The Okafor family").
func tree_title() -> String:
	return TREE_TITLE % _life.household.surname


## Generations for [FamilyTreePanel], oldest first.
func tree_generations() -> Array[Dictionary]:
	var household: Household = _life.household
	var by_generation: Dictionary = {}
	var seen: Dictionary = {}
	for entry: Dictionary in household.history:
		var entry_id: String = String(entry.get("id", ""))
		if entry.get("kind") == Household.HISTORY_MOVED_OUT and household.get_person(entry_id) == null:
			continue
		if seen.has(entry_id) and entry.get("kind") != Household.HISTORY_MEMORIAL:
			continue
		var memorial: bool = entry.get("kind") == Household.HISTORY_MEMORIAL
		var parts: PackedStringArray = [TREE_MEMORIAL % int(entry.get("age", 0)) if memorial else TREE_MOVED_OUT]
		_append_ties(parts, Array(entry.get("partner_names", [])), Array(entry.get("child_names", [])), Array(entry.get("parents", [])))
		_add_to_generation(by_generation, int(entry.get("generation", 1)), {
			"name": "%s %s" % [entry.get("name", ""), entry.get("surname", "")],
			"portrait": _memorial_portrait(entry),
			"line": TREE_SEPARATOR.join(parts), "memorial": memorial})
		seen[entry_id] = true
	for member: Resident in household.members:
		var parts: PackedStringArray = [TREE_AT_HOME]
		var partner_id: String = household.get_partner_id(member.id, _life.relationships.get_stage_ids(), _life.relationships.partner_stage)
		_append_ties(parts, [household.get_name_of(partner_id)] if not partner_id.is_empty() else [], Array(household.get_child_names(member.id)), member.parent_ids)
		_add_to_generation(by_generation, member.generation, {"name": member.get_full_name(), "portrait": portrait(member),
			"line": TREE_SEPARATOR.join(parts), "memorial": false})
	var numbers: Array = by_generation.keys()
	numbers.sort()
	var generations: Array[Dictionary] = []
	for number: Variant in numbers:
		generations.append({"number": number, "people": by_generation[number]})
	return generations


func _append_ties(parts: PackedStringArray, partners: Array, children: Array, parent_ids: Array) -> void:
	if not partners.is_empty():
		parts.append(TREE_PARTNER % join_names(PackedStringArray(partners)))
	if not children.is_empty():
		parts.append(TREE_PARENT_OF % join_names(PackedStringArray(children)))
	var parents: PackedStringArray = []
	for parent_id: Variant in parent_ids:
		var parent_name: String = _life.household.get_name_of(String(parent_id))
		if not parent_name.is_empty():
			parents.append(parent_name)
	if not parents.is_empty():
		parts.append(TREE_CHILD_OF % join_names(parents))


func _add_to_generation(by_generation: Dictionary, number: int, person: Dictionary) -> void:
	if not by_generation.has(number):
		by_generation[number] = [] as Array[Dictionary]
	(by_generation[number] as Array).append(person)


# --- Moments and toasts -----------------------------------------------------------------------

## The moment card for [param event] ({} when it is a toast or nothing):
## [code]{"kind", "title", "text", "button", "portraits": Array[Texture2D]}[/code].
## [param place] names where it happens (the wedding venue).
func moment_for(event: Dictionary, place: String = "", keepsake_given: bool = false) -> Dictionary:
	var household: Household = _life.household
	var person: Resident = household.get_person(String(event.get("resident_id", "")))
	var other: Resident = household.get_person(String(event.get("other_id", "")))
	match String(event.get("type", "")):
		HouseholdLife.EVENT_MARRIED:
			if person == null or other == null:
				return {}
			return _moment(MomentCard.KIND_WEDDING, person, other, WEDDING_TITLE, WEDDING_TEXT, WEDDING_BUTTON,
				{"place": place if not place.is_empty() else WEDDING_HOME})
		HouseholdLife.EVENT_MOVED_IN:
			if person == null or other == null:
				return {}
			return _moment(MomentCard.KIND_MOVED_IN, person, other, MOVED_IN_TITLE, MOVED_IN_TEXT, MOVED_IN_BUTTON)
		HouseholdLife.EVENT_CHILD:
			if person == null:
				return {}
			var parent_names: PackedStringArray = []
			var portraits: Array[Texture2D] = []
			for parent_id: Variant in event.get("parent_ids", []):
				parent_names.append(household.get_name_of(String(parent_id)))
				var parent: Resident = household.get_person(String(parent_id))
				if parent != null:
					portraits.append(portrait(parent))
			portraits.append(portrait(person))
			var text: String = CHILD_ADOPTED_TEXT if event.get("route") == HouseholdRules.ROUTE_ADOPT else CHILD_BORN_TEXT
			var moment: Dictionary = _moment(MomentCard.KIND_CHILD, person, null, CHILD_TITLE, text, CHILD_BUTTON, {"parents": join_names(parent_names)})
			moment["portraits"] = portraits
			return moment
		HouseholdLife.EVENT_GREW_UP:
			if person == null:
				return {}
			if person.stage == _life.stages.get_first_adult_stage():
				return _moment(MomentCard.KIND_GREW_UP, person, null, ADULT_TITLE, ADULT_TEXT, GREW_UP_BUTTON)
			if person.stage == _life.stages.get_last_stage():
				return _moment(MomentCard.KIND_GREW_UP, person, null, ELDER_TITLE, ELDER_TEXT, GREW_UP_BUTTON)
		HouseholdLife.EVENT_PASSED:
			var memorial: Dictionary = event.get("memorial", {})
			var fields: Dictionary = _memorial_fields(memorial)
			fields["age"] = int(memorial.get("age", 0))
			fields["keepsake"] = FAREWELL_KEEPSAKE if keepsake_given else ""
			return {"kind": MomentCard.KIND_FAREWELL, "title": FAREWELL_TITLE.format(fields), "text": FAREWELL_TEXT.format(fields),
				"button": FAREWELL_BUTTON.format(fields), "portraits": [_memorial_portrait(memorial)] as Array[Texture2D]}
		HouseholdLife.EVENT_NEWCOMER:
			if person == null:
				return {}
			return _moment(MomentCard.KIND_NEWCOMER, person, null, NEWCOMER_TITLE, NEWCOMER_TEXT, NEWCOMER_BUTTON)
	return {}


## The toast for [param event] ("" when it is a moment or nothing).
func toast_for(event: Dictionary) -> String:
	var household: Household = _life.household
	var person: Resident = household.get_person(String(event.get("resident_id", "")))
	var other: Resident = household.get_person(String(event.get("other_id", "")))
	match String(event.get("type", "")):
		HouseholdLife.EVENT_MET:
			return person.fill_text(TOAST_MET, other) if person != null and other != null else ""
		HouseholdLife.EVENT_STAGE:
			var text: String = String(STAGE_TOASTS.get(String(event.get("stage", "")), ""))
			return person.fill_text(text, other) if person != null and other != null and not text.is_empty() else ""
		HouseholdLife.EVENT_GREW_UP:
			if person != null and not _life.stages.is_adult_stage(person.stage):
				return person.fill_text(TOAST_TEEN)
		HouseholdLife.EVENT_MOVED_OUT:
			return person.fill_text(TOAST_MOVED_OUT) if person != null else ""
	return ""


## "Ada, Rowan and Pip".
static func join_names(names: PackedStringArray) -> String:
	var kept: PackedStringArray = []
	for name: String in names:
		if not name.is_empty():
			kept.append(name)
	if kept.size() <= 1:
		return "".join(kept)
	return NAME_SEPARATOR.join(kept.slice(0, kept.size() - 1)) + LAST_NAME_SEPARATOR + kept[kept.size() - 1]


func _moment(kind: String, person: Resident, other: Resident, title: String, text: String, button: String, extra: Dictionary = {}) -> Dictionary:
	var portraits: Array[Texture2D] = [portrait(person)]
	if other != null:
		portraits.append(portrait(other))
	return {"kind": kind, "title": person.fill_text(title, other, extra), "text": person.fill_text(text, other, extra),
		"button": person.fill_text(button, other, extra), "portraits": portraits}


## Someone who is only a history entry any more: their colour, in soft greys.
static func _memorial_portrait(memorial: Dictionary) -> Texture2D:
	return UiIcons.get_portrait(Color.from_string(String(memorial.get("colour", "")), Color.GRAY).lerp(Color.WHITE, MEMORIAL_FADE), MEMORIAL_HAIR, true)


## Pronoun fields for a memorial entry (the person is no longer a Resident).
func _memorial_fields(memorial: Dictionary) -> Dictionary:
	var stand_in: Resident = Resident.from_dict({"id": memorial.get("id", ""), "name": memorial.get("name", ""),
		"surname": memorial.get("surname", ""), "gender": memorial.get("gender", "")}, null, GameData.get_table(Resident.FAMILY_TABLE))
	return stand_in.text_fields()
