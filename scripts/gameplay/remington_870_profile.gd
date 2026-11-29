class_name Remington870Profile
extends WeaponProfile

@export_range(1, 12) var capacity := 6
@export_range(1.0, 200.0) var shot_range := 42.0
@export_range(1, 12) var pellet_count := 7
@export_range(0.0, 10.0, 0.1, "suffix:°") var spread_degrees := 2.8

@export_range(0.1, 2.0, 0.01, "suffix:s") var pump_duration := 0.56
@export_range(0.5, 1.0, 0.01) var moe_pump_duration_scale := 0.90
@export_range(0.1, 2.0, 0.01, "suffix:s") var shell_duration := 0.76
@export_range(0.5, 1.0, 0.01) var carrier_shell_duration_scale := 0.85
@export_range(0.1, 1.0, 0.01, "suffix:s") var reload_recovery := 0.19
@export_range(0.1, 1.0, 0.01, "suffix:s") var draw_duration := 0.35
@export_range(0.1, 1.0, 0.01, "suffix:s") var stow_duration := 0.26
@export_range(0.5, 3.0, 0.05) var ads_entry_scale := 1.32
