class_name TrainRideCutscene
extends Cutscene

static func leave_harbour() -> void:
	Travel.ride_train(Travel.SILVER_STATION)
