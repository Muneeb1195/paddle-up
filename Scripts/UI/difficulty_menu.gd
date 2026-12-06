extends Control

class_name DifficultyMenu

@onready var easy: Button = $Panel/MarginContainer/MainVBox/Easy
@onready var medium: Button = $Panel/MarginContainer/MainVBox/Medium
@onready var hard: Button = $Panel/MarginContainer/MainVBox/Hard

func _ready() -> void:
	ButtonTweenHelper.bind_subtree(self)
