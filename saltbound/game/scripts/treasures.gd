class_name Treasures
extends RefCounted
## The first eight treasures. Each is one of a kind, and goes in the cabinet at home. Owned by the crew, see crew.gd.
##
## place: which place it is hidden at, see places.gd. how: "lies" in the open, "chest" in a box, "buried" under sand.
## pays: what a trader gives for it. hint: what the empty shelf says.

const ALL: Dictionary[StringName, Dictionary] = {
	&"ship_bell": {"name": "The freighter's bell", "place": &"wreck", "how": &"lies", "pays": 180, "hint": "It fell when the bow broke off. Too heavy to swim up with"},
	&"brass_compass": {"name": "Brass compass", "place": &"wreck", "how": &"lies", "pays": 90, "hint": "Where a ship is steered from"},
	&"pocket_watch": {"name": "Pocket watch", "place": &"wreck", "how": &"lies", "pays": 80, "hint": "Somebody left it by their bed"},
	&"bronze_shark": {"name": "Bronze shark", "place": &"wreck", "how": &"chest", "pays": 140, "hint": "Listed on the cargo papers, never delivered"},
	&"silver_goblets": {"name": "Pair of goblets", "place": &"sandbar", "how": &"buried", "pays": 120, "hint": "Buried where one palm stands alone"},
	&"old_dagger": {"name": "Old dagger", "place": &"rocks", "how": &"buried", "pays": 150, "hint": "The gulls have nested on it for years"},
	&"marble_head": {"name": "Marble head", "place": &"reef", "how": &"lies", "pays": 160, "hint": "Someone looks out from under the reef"},
	&"spider_shell": {"name": "Giant spider shell", "place": &"home", "how": &"buried", "pays": 70, "hint": "Much closer to home than you think"},
}
