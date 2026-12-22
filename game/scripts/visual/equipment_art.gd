class_name EquipmentArt
extends RefCounted

const Common = preload("res://scripts/visual/common_gear139.gd")
const BASE = preload("res://assets/art/pixel_v03/rider_atlas.png")
const ERAS = "res://assets/art/pixel_v03/equipment_eras.png"
const NASAL = "res://assets/art/pixel_v041/nasal_head.png"
const HorseSkin = preload("res://scripts/visual/horse_skin.gd")
const SHIELDS = "res://assets/art/pixel_v03/shield_fields.png"
const TORSOS = [Rect2(46,33,392,457),Rect2(494,37,385,461),Rect2(913,30,384,466),Rect2(1345,37,386,459)]
const HEADS = [Rect2(122,500,304,356),Rect2(554,510,281,348),Rect2(911,510,382,354),Rect2(1409,503,298,363)]
const FIELDS = [Rect2(132,36,441,575),Rect2(685,36,445,575),Rect2(131,639,443,574),Rect2(683,637,447,576)]
const MANIFEST_PATH = "res://data/equipment_art_v051.json"
static var _manifest: Dictionary = {}
static var _manifest_loaded = false
static var _textures: Dictionary = {}
const MAX_CACHED_TEXTURES = 12
static var compact141=false

static func trim141()->void:
	_textures.clear()
	_battle.clear()

static func descriptor(stats: Dictionary, slot: String) -> Dictionary:
	var id=str(stats.get(slot+"_art",""))
	if Common.HATS.has(id) or Common.CLOTH.has(id) or id in Common.ARMOUR158:
		return Common.descriptor(id)
	if not _manifest_loaded:
		_manifest_loaded = true
		if FileAccess.file_exists(MANIFEST_PATH):
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
			if parsed is Dictionary:
				_manifest = parsed
	return _manifest.get(str(stats.get(slot+"_art","")),{})

static func equipment_texture(stats: Dictionary, slot: String) -> Texture2D:
	var entry = descriptor(stats,slot)
	if entry.is_empty():
		return null
	var id = str(stats.get(slot+"_art",""))
	if _textures.has(id):
		var cached = _textures[id]
		_textures.erase(id)
		_textures[id] = cached
		return cached
	if not _textures.has(id):
		if _textures.size() >= (4 if compact141 else MAX_CACHED_TEXTURES):
			_textures.erase(_textures.keys()[0])
		var path = str(entry.get("image_path",""))
		if not ResourceLoader.exists(path):
			return null
		var texture = load(path) as Texture2D
		if texture==null:
			_textures[id] = null
			return null
		var rectangle: Array = entry.get("source_region",[0,0,texture.get_width(),texture.get_height()])
		var original: Array = entry.get("source_size",[texture.get_width(),texture.get_height()])
		var ratio = texture.get_size()/Vector2(float(original[0]),float(original[1]))
		_textures[id] = region(texture,Rect2(Vector2(float(rectangle[0]),float(rectangle[1]))*ratio,Vector2(float(rectangle[2]),float(rectangle[3]))*ratio))
	return _textures[id]

## ART-090: battle-size pixel sprites baked by tools/battle_sprites_v090.gd.
## The ~1250 px plates sampled NEAREST at 45-150 screen px read as speckle;
## these are box-filtered, palette-reduced and edge-lined at 1.25 texels per
## world unit, with mipmaps for the zoomed-out run-up. Cloth armours come in
## the rider's arms; "bend_l" is the pre-mirrored bend for riders facing left.
const BATTLE_DIR = "res://assets/art/battle090/"
static var _battle: Dictionary = {}

static func _battle_texture(path: String) -> Texture2D:
	if _battle.has(path):
		return _battle[path]
	var result: Texture2D = null
	if ResourceLoader.exists(path):
		var source = load(path) as Texture2D
		var image = source.get_image() if source!=null else null
		if image!=null and not image.is_empty():
			image = image.duplicate()
			if image.is_compressed():
				image.decompress()
			image.generate_mipmaps()
			var canvas = CanvasTexture.new()
			canvas.diffuse_texture = ImageTexture.create_from_image(image)
			canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			result = canvas
	if _battle.size()>=(8 if compact141 else 48):
		_battle.erase(_battle.keys()[0])
	_battle[path] = result
	return result

static func battle_torso_for(stats: Dictionary, design: String, facing: int, red: bool = false) -> Texture2D:
	var id = str(stats.get("armor_art",""))
	if not id.is_empty():
		var variant = preload("res://scripts/visual/heraldry.gd").mirrored_key(design,facing)
		var dressed = _battle_texture(BATTLE_DIR+"armor/%s__%s.png" % [id,variant])
		if dressed!=null:
			return dressed
		var plain = _battle_texture(BATTLE_DIR+"armor/%s.png" % id)
		if plain!=null:
			return plain
	return torso_for(stats,red)

static func battle_helmet_for(stats: Dictionary) -> Texture2D:
	var id = str(stats.get("helmet_art",""))
	if not id.is_empty():
		var sprite = _battle_texture(BATTLE_DIR+"helmet/%s.png" % id)
		if sprite!=null:
			return sprite
	return helmet_for(stats)

static func torso_for(stats: Dictionary, red: bool = false) -> Texture2D:
	var texture = equipment_texture(stats,"armor")
	return texture if texture!=null else torso(int(stats.get("armor_tier",0)),red)

static func helmet_for(stats: Dictionary) -> Texture2D:
	var texture = equipment_texture(stats,"helmet")
	return texture if texture!=null else helmet(int(stats.get("helmet_tier",0)),bool(stats.get("gilt",false)))

static func torso(tier: int, red: bool = false) -> AtlasTexture:
	if tier > 0:
		return region(load(ERAS),TORSOS[clampi(tier-1,0,3)])
	return region(BASE,Rect2(40,929,258,294) if red else Rect2(34,40,259,272))

static func helmet(tier: int, gilt: bool = false) -> AtlasTexture:
	if tier == 0:
		return region(load(NASAL),Rect2(100,38,890,1390))
	if tier >= 2:
		return region(load(ERAS),HEADS[clampi(tier-2,0,3)])
	return region(BASE,Rect2(391,944,194,258) if gilt else Rect2(388,62,194,237))

static func shield(design: String) -> AtlasTexture:
	var index = {"bend":0,"chevron":1,"cross":2,"diamond":3}.get(design,0)
	return region(load(SHIELDS),FIELDS[index])

static func region(texture: Texture2D, rectangle: Rect2) -> AtlasTexture:
	var atlas = AtlasTexture.new()
	atlas.atlas = texture
	atlas.region = rectangle
	return atlas

static func item_icon(item: Dictionary) -> Texture2D:
	match str(item.get("slot","")):
		"armor": return torso_for(item.stats,item.id=="mail_fr")
		"helmet":
			var gear = helmet_for(item.stats)
			# Cropping the empty face area is shop-only. Keep the mounted
			# brim registered against the player's eyes in both directions.
			if item.id=="hat_courier158" and gear!=null:return region(gear,Rect2(0,0,78,30))
			if item.id=="hat_straw139" and gear!=null:return region(gear,Rect2(0,0,82,31))
			return gear
		"crest": return shield(str(item.stats.get("heraldry","bend")))
		"shield": return shield({"英格兰":"bend","法兰西":"chevron","德意志":"cross","意大利":"diamond"}.get(str(item.get("region","")),"bend"))
		# Use the coat actually equipped in battle; the old atlas head made
		# grey/black/flaxen horses all appear bay in the shop.
		"horse":
			if item.stats.get("horse_coat","")=="donkey":
				return load(Common.ROOT+"donkey_icon.png") as Texture2D
			return HorseSkin.coat_texture(str(item.stats.get("horse_coat","bay")))
	return region(BASE,Rect2(935,1048,298,87))
