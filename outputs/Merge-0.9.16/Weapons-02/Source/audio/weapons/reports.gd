extends "res://WorkshopMod/original/audio/weapons/reports.gd"
const OriginalSounds=preload("res://WorkshopMod/original/audio/weapons/reports.gd")
const CatalogRows=preload("res://items/parts.tres")

static func report(stats:Dictionary,models:Dictionary)->String:
    if not stats.get("silenced",false) and models.get("muzzle")!="suppressor":
        if stats.get("profile")=="stun":return "coil"
        if stats.get("profile")=="acid":return "flame"
    return OriginalSounds.report(stats,models)

static func pitch(models:Dictionary)->float:
    var tone:=OriginalSounds.pitch(models)
    var base:Dictionary=CatalogRows.models.get(models.get("base",""),{})
    if base.get("profile")=="acid":tone*=.73
    if base.get("profile")=="stun":tone*=1.17
    return tone
