class_name SpriteStrip
extends RefCounted
## Convierte una tira horizontal de cuadros (PNG) en un AnimatedSprite2D listo para usar.
## Los SpriteFrames se guardan en caché: cientos de enemigos comparten los mismos.

## Material de destello blanco compartido. Solo se asigna mientras dura el destello,
## así el resto del tiempo los sprites siguen dibujándose por lotes.
static var flash_material: ShaderMaterial:
	get:
		if _flash_material == null:
			var shader := Shader.new()
			shader.code = """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(1.0, 1.0, 1.0, c.a);
}
"""
			_flash_material = ShaderMaterial.new()
			_flash_material.shader = shader
		return _flash_material

static var _flash_material: ShaderMaterial
static var _cache: Dictionary = {}


## `animations` = { nombre: [ [índices de cuadros], fps ] }. La primera es la que se reproduce.
static func make_sprite(path: String, frame_size: Vector2i, animations: Dictionary) -> AnimatedSprite2D:
	# La clave incluye las animaciones: el mismo PNG puede usarse con distintas
	# animaciones (p. ej. el Farolero del menú solo usa "idle").
	var key := "%s|%s|%s" % [path, frame_size, animations]
	if not _cache.has(key):
		_cache[key] = _build_frames(load(path), frame_size, animations)
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = _cache[key]
	sprite.play(animations.keys()[0])
	return sprite


static func _build_frames(texture: Texture2D, frame_size: Vector2i, animations: Dictionary) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim_name: String in animations:
		var indices: Array = animations[anim_name][0]
		var fps: float = animations[anim_name][1]
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, fps)
		frames.set_animation_loop(anim_name, true)
		for index: int in indices:
			var atlas := AtlasTexture.new()
			atlas.atlas = texture
			atlas.region = Rect2(index * frame_size.x, 0, frame_size.x, frame_size.y)
			frames.add_frame(anim_name, atlas)
	return frames
