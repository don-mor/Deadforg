extends "res://WorkshopMod/original/network/exchange/ledger.gd"

const NativeLedger=preload("res://WorkshopMod/original/network/exchange/ledger.gd")
const Rules=preload("res://WorkshopMod/Rules.gd")

# Prevent confirming a co-op build the workshop would reject on delivery. Keep
# previews of unfinished collaborations and the original ownership checks.
static func validate(session:Node,trade:Dictionary)->Dictionary:
    var result:=NativeLedger.validate(session,trade)
    if trade.mode!="ranged" or result.error or result.why:return result
    var kit:Dictionary=result.kit
    result.why=Rules.missing(kit)
    if not result.why and kit.has("sight") and not Rules.rail(result.preview.models.get("base","")):
        result.why="gear_invalid"
    return result
