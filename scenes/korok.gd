extends Node2D
## Draws the korok from what the player picks. Nothing is drawn until a body
## is set. Everything else goes in a slot, either on the body or on something
## already placed. Example: the nose slot on a face.
##
## An Instance is a config entry, like the green-spearhead face. A Layer is an
## instance drawn on the korok, with its own values, like a blue nose. Layers
## are children of what they're placed on and named after their slot, so a
## face's nose is at "face/nose" and is removed with the face.
##
## Inspect with `describe()` or `layer_at("face/nose").values`.

## Emitted after anything is placed, so the UI can follow along. For example,
## the nose panel can show the new face's nose.
signal placed(instance: KorokConfig.Instance, holder: KorokConfig.Instance)

## Emitted after anything is removed, so the UI can follow along. For example,
## the nose panel can show the new face's nose.
signal removed(instance: KorokConfig.Instance, holder: KorokConfig.Instance)

## One placed thing, drawn as a sprite.
class Layer extends Sprite2D:
  ## The config entry this layer draws.
  var instance: KorokConfig.Instance

  ## This layer's values, like { "color": "blue" }.
  var values: Dictionary

  ## False for something put in automatically as a slot's default. Defaults
  ## are not carried over to a new body, so they are made again from it.
  var chosen: bool

  ## e.g. "face/nose: nose { "color": "blue" }, default".
  func _to_string() -> String:
    var how := "chosen" if chosen else "default"
    return "%s: %s %s, %s" % [_slot_path(), instance.id, values, how]

  func _slot_path() -> String:
    var parent := get_parent() as Layer
    if parent == null:
      return "body"

    if not (parent.get_parent() is Layer):
      return name

    return "%s/%s" % [parent._slot_path(), name]


var _body: Layer


## The layer at a slot path like "face/nose", or null.
func layer_at(slot_path: String) -> Layer:
  if _body == null:
    return null

  return _body.get_node_or_null(NodePath(slot_path))


## Every layer, one per line, indented under its holder.
func describe() -> String:
  if _body == null:
    return "(no body)"

  var lines: Array[String] = []
  _describe_into(_body, "", lines)
  return "\n".join(lines)


func _describe_into(layer: Layer, indent: String, lines: Array[String]) -> void:
  lines.append(indent + str(layer))
  for child in layer.get_children():
    if child is Layer:
      _describe_into(child, indent + "  ", lines)


## Swaps the body. Whatever the player placed on the old body moves to the new
## one, into the slot with the same name if the new body has it.
func set_body(body: KorokConfig.Instance, values: Dictionary) -> void:
  var carried: Array[Layer] = []
  var existing_face: Layer

  if _body != null:
    for child in (_body.get_children() as Array[Layer]):

      if child.name != "nose":
        carried.append(child)

      if child.name == "face":
        existing_face = child

    KorokLog.debug("leaving %s, carrying %s" % [_body, carried.map(func(layer: Layer) -> String: return str(layer))])
    remove_child(_body)
    _body.queue_free()

  KorokLog.info("body is now %s %s" % [body.id, values])
  _body = _make_layer(body, values, null, null)
  _body.name = "Body"
  _body.chosen = true
  add_child(_body)
  placed.emit(body, null)

  # Nose that matches body colour should be handled by the defaults of a new face
  # we construct below or by _place_again of existing face
  remove(body, "nose")

  # Make sure we start with a face
  if not existing_face:
    var face: KorokConfig.Instance = _face_from_body(body)
    KorokLog.debug("no face to carry over, so starting with %s" % face.id)
    place(face, _values_from_body(face))

  for layer in carried:
    _place_again(layer)

func _get_color(instance: KorokConfig.Instance) -> String:
  var color_i = instance.properties.find(
    func(property):
      return property.name == "color"
  )

  if color_i == -1:
    return "idk"

  return instance.properties[color_i].name

func _face_from_body(body: KorokConfig.Instance) -> KorokConfig.Instance:
  var _config = KorokConfig.load_resources()
  var faces: Array[KorokConfig.Instance] = _config.instances_for(body.slots["face"])

  return faces[0]

func _nose_from_face(face: KorokConfig.Instance, body_color: String) -> KorokConfig.Instance:
  var _config = KorokConfig.load_resources()
  var noses: Array[KorokConfig.Instance] = _config.instances_for(face.slots["nose"])

  var matching_body_color = func(nose):
    var nose_color = _get_color(nose)
    return nose_color == body_color

  var i = noses.find(matching_body_color)

  if i == -1:
    return noses[0]

  return noses[i]

## Puts the instance in a slot that accepts it: the preferred slot if there is
## one by that name, otherwise the first empty one, otherwise the first one.
## Returns null before a body is set, or when nothing has a slot for it.
func place(instance: KorokConfig.Instance, values: Dictionary, preferred_slot := "", chosen := true) -> Layer:
  if _body == null:
    return null

  var placement := _find_slot_placement(instance.category, preferred_slot)
  if not Placement.exists(placement):
    KorokLog.warn("no slot takes %s %s" % [instance.category, instance.id])
    return null

  var holder := placement.holder
  var slot := placement.slot

  var old := holder.get_node_or_null(NodePath(slot.name))
  if old != null:
    KorokLog.info("removed %s" % old)
    holder.remove_child(old)
    old.queue_free()
    removed.emit(old, holder.instance)

  var layer := _make_layer(instance, values, holder, slot)
  layer.chosen = chosen
  holder.add_child(layer)
  KorokLog.info("placed %s on %s" % [layer, holder.instance.id])
  placed.emit(instance, holder.instance)

  for own_slot in instance.slots.values():
    if own_slot.default != null:
      place(own_slot.default, _values_from_body(own_slot.default), own_slot.name, false)

  return layer

func remove(parent_instance: KorokConfig.Instance, slot_to_remove: String) -> Layer:
  if _body == null:
    return null

  var placement := _find_slot_placement(parent_instance.category, slot_to_remove)

  if not Placement.exists(placement):
   return null

  var holder: Layer = placement.holder
  var slot: KorokConfig.Slot = placement.slot
  var current_to_remove := holder.get_node_or_null(NodePath(slot.name))

  if current_to_remove == null:
    return null

  KorokLog.info("removed %s" % current_to_remove)
  holder.remove_child(current_to_remove)
  current_to_remove.queue_free()

  removed.emit(current_to_remove, holder.instance)

  return current_to_remove


## Places a layer from the old body again, then whatever the player chose to
## put on it. Defaults are left out, since placing the layer makes them anew.
func _place_again(old: Layer) -> void:
  var slot_name := String(old.name)
  if place(old.instance, old.values, slot_name, true) == null:
    return

  for child in old.get_children():
    if child is Layer and child.chosen:
      _place_again(child)


class Placement:
  var holder: Layer
  var slot: KorokConfig.Slot

  static var NIL := Placement.new()

  func is_empty() -> bool:
    return slot != null

  static func exists(placement: Placement):
    return placement != NIL

  static func from_dict(data: Dictionary) -> Placement:
    if not data.has("holder") and not data.has("slot"):
      return NIL

    assert(data.has("holder") and data.has("slot"), "Placement must have both holder and slot")

    var placement := Placement.new()

    placement.holder = data.holder
    placement.slot = data.slot

    return placement


## Every slot that accepts the category, on the body and on everything placed
## on it. Returns the preferred slot if there is one by that name, otherwise
## the first empty one, otherwise the first one.
func _find_slot_placement(category: String, preferred_slot: String) -> Placement:
  var candidates: Array[Placement] = []
  var to_visit: Array[Layer] = [_body]
  while not to_visit.is_empty():
    var layer: Layer = to_visit.pop_front()
    for slot in layer.instance.slots.values():
      if slot.accepts.has(category):
        candidates.append(Placement.from_dict({ "holder": layer, "slot": slot }))

    for child in layer.get_children():
      if child is Layer:
        to_visit.append(child)

  KorokLog.debug("slots that take %s: %s (preferred: '%s')" % [category,
    candidates.map(func(c: Placement) -> String: return "%s.%s" % [c.holder.instance.id, c.slot.name]),
    preferred_slot])
  for candidate in candidates:
    if candidate.slot.name == preferred_slot:
      return candidate

  for candidate in candidates:
    if not candidate.holder.has_node(NodePath(candidate.slot.name)):
      return candidate

  return Placement.NIL if candidates.is_empty() else candidates[0]


## A default picks up whatever values the body has for its properties, so the
## nose starts out the body's color.
func _values_from_body(instance: KorokConfig.Instance) -> Dictionary:
  var values := {}
  for property in instance.choices():
    if _body.values.has(property.name):
      values[property.name] = _body.values[property.name]

  return values


func _make_layer(instance: KorokConfig.Instance, values: Dictionary, holder: Layer, slot: KorokConfig.Slot) -> Layer:
  var layer := Layer.new()
  layer.instance = instance
  layer.values = values

  var picture_values := values.duplicate()
  picture_values["body"] = instance.id if _body == null else _body.instance.id
  if holder != null:
    picture_values["holder"] = holder.instance.id

  var path := instance.texture_path(picture_values)
  layer.texture = load(path)
  if layer.texture == null:
    KorokLog.warn("%s has no texture at %s" % [instance.id, path])

  layer.self_modulate = instance.tint_for(values)
  KorokLog.debug("%s: texture %s, tint %s" % [instance.id, path, layer.self_modulate.to_html(false)])
  if slot == null:
    return layer

  layer.name = slot.name
  layer.z_index = slot.z

  # A hand puts a held item's grip on its position, and a face slot puts the
  # face's painted middle there.
  if slot.has_position and instance.anchor() != null:
    _put_on_slot(layer, slot, instance.anchor())
    return layer

  # Anything else, like a nose, is painted on the same canvas as its holder,
  # so it copies the holder's offset to line up with it.
  layer.centered = holder.centered
  layer.offset = holder.offset
  return layer


## Draws the layer with the anchor's point on the slot's position, turned and
## scaled around that point. The art is already painted turned by the
## anchor's rotation, so that comes off the slot's rotation.
func _put_on_slot(layer: Layer, slot: KorokConfig.Slot, anchor: KorokConfig.Anchor) -> void:
  layer.centered = false
  layer.offset = -anchor.point
  layer.position = slot.position - _body.texture.get_size() / 2
  layer.rotation_degrees = slot.rotation - anchor.rotation
  layer.scale = Vector2.ONE * layer.instance.scale
  KorokLog.debug("%s on %s at %s: anchor %s, turned %s°, scale %s" % [
    layer.instance.id, slot.name, slot.position, anchor.point, layer.rotation_degrees, layer.scale.x])


# design thoughts
#
# items slot into body parts. pose changes mean stuff may need to move/rotate,
# which is what slot position + rotation are for
#
# buttons first, drag and drop later: drop zones for collision checks
#
# data flow:
#   korok.yaml -> YAML -> ConfigSchema (right fields/types?) ->
#   ConfigReferences (does everything exist?) -> KorokConfig
#
# signal / data flow:
#   panel fires on "picked something" (option_selected)
#   -> korok updates itself, says "placed this" (placed)
#   -> main.gd picks it up, fixes up the panels (enable stuff, swap nose pics)
#   panels don't know about the korok, korok doesn't know about panels.
#   main.gd is the parent of both, so it wires them up
#
# original plan + where it landed:
#   - button class firing a signal -> OptionPanel. body / body part / item
#     buttons collapsed into one, since body parts and items both fill slots
#   - korok has a body + free floating items. body yes, free items not yet
#   - body: slots w/ fixed spots + angles, built-in bits like hands, texture.
#     all in yaml now
#   - body part: lives in a slot, can have variants + its own slots (nose!)
#   - item: grip point, goes at its slot's position/rotation. needs cropped
#     upright art, accessories aren't there yet
#   - yaml -> load -> validate -> button per entry: done
#   - no items before a body: korok ignores them, panels not disabled yet
#   - main scene has the korok + floating items
#   - clicking a body:
#     1. no body yet: set it, enable the rest (enable part still todo)
#     2. new body: swap it, carry stuff over (done)
#     3. body unset: clear everything (todo)
#   - clicking a body part / item: korok shoves it in a slot that takes it,
#     as long as there's a body
