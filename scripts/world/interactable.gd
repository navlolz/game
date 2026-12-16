extends Node3D
## Generic interactable driven by callables.
var prompt_fn: Callable
var interact_fn: Callable

func get_prompt(player, hit := Vector3.ZERO) -> String:
	return prompt_fn.call(player, hit) if prompt_fn.is_valid() else ""

func interact(player, action: String, hit := Vector3.ZERO) -> void:
	if interact_fn.is_valid():
		interact_fn.call(player, action, hit)
