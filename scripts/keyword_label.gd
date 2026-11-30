class_name KeywordLabel
extends RichTextLabel
## A RichTextLabel whose keyword hints (see KeywordBook) show as a box: the keyword's icon
## and name in its colour, then its definition. Other hints (a Ward's "Blocks 30%...") keep
## the plain tooltip. Use it for descriptions the mouse can reach; the label needs a mouse
## filter other than IGNORE for hints to show.


func _make_custom_tooltip(for_text: String) -> Object:
	var key := KeywordBook.key_of_definition(for_text)
	return KeywordBook.make_box(key) if key != "" else null
