extends Control

class_name DifficultyMenu

@onready var easy: Button = $VBoxContainer/Easy
@onready var medium: Button = $VBoxContainer/Medium
@onready var hard: Button = $VBoxContainer/Hard

func _ready() -> void:
	ButtonTweenHelper.bind_subtree(self)
