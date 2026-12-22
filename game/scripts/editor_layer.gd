extends Node2D
# Слой отрисовки: рисует свой слой сам (draw_* доступны только на этом узле),
# а данные и логику берёт из корневого game.gd. Перерисовывается только по запросу.

var game: Node2D
var layer_name := ""


func _draw() -> void:
	if game == null:
		return
	match layer_name:
		"corridor":
			game.draw_editor_layer_corridor(self)
		"static":
			game.draw_editor_layer_static(self)
		"overlay":
			game.draw_editor_layer_overlay(self)
		"menu_static":
			game.draw_menu_layer_static(self)
		"menu_label":
			game.draw_menu_layer_label(self)
