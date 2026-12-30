class_name PersonNames
extends RefCounted
## Names for residents and travellers.

const MEN: Array[String] = ["Aldric", "Bram", "Corwin", "Dunstan", "Edric", "Fenn", "Garrick", "Hal", "Ivo", "Jorah", "Kester", "Leofric", "Merek", "Nevin", "Osric", "Perrin", "Rafe", "Soren", "Tobias", "Ulric", "Wat", "Yorick"]
const WOMEN: Array[String] = ["Agnes", "Brenna", "Cecily", "Dagny", "Edith", "Freya", "Greta", "Hilda", "Isolde", "Joan", "Kestrel", "Linnet", "Maud", "Nerys", "Orla", "Petra", "Rowena", "Sibyl", "Tamsin", "Una", "Winifred", "Ysolt"]
const LAST: Array[String] = ["Ashdown", "Blackwood", "Carrow", "Dunmere", "Eldridge", "Fallow", "Grimshaw", "Harrow", "Ketteridge", "Loxley", "Marsh", "Netherby", "Oakes", "Pike", "Quill", "Reeve", "Stonor", "Thorne", "Underhill", "Vane", "Weir", "Yarrow"]


static func pick(seed_value: int, woman: bool) -> String:
	var h := absi(hash([seed_value, "name"]))
	var first := WOMEN if woman else MEN
	return "%s %s" % [first[h % first.size()], LAST[(h / 97) % LAST.size()]]
