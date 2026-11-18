extends StaticBody3D
## The existing E interaction ray reaches the actor through its body collider.


func interact(_actor: CharacterBody3D) -> bool:
	return get_parent().next_animation()


func get_prompt() -> String:
	return get_parent().animation_prompt()
