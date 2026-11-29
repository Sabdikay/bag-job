class_name AA12Profile
extends WeaponProfile

@export_range(1, 99) var capacity := 12
@export_range(1, 1200) var rounds_per_minute := 360
@export_range(1.0, 200.0) var shot_range := 34.0
@export_range(1, 12) var pellet_count := 6
@export_range(0.0, 10.0, 0.1, "suffix:°") var spread_degrees := 3.4
@export_range(0.0, 2.0, 0.05) var spray_scale := 1.15
@export_range(0.1, 4.0, 0.01, "suffix:s") var reload_duration := 1.88
@export_range(0.1, 1.0, 0.01, "suffix:s") var reload_recovery := 0.30
@export_range(0.1, 1.0, 0.01, "suffix:s") var draw_duration := 0.53
@export_range(0.1, 1.0, 0.01, "suffix:s") var stow_duration := 0.42
@export_range(0.5, 3.0, 0.05) var ads_entry_scale := 1.60
