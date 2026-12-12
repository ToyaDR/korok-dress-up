# The korok config

`korok.yaml` lists everything the game can draw. `KorokConfig` loads it at
startup.

## Instances and layers

An instance is one config entry, like `body_part.nose.instances.nose`. Its
layers have the values, like color.

A layer is an instance drawn on the korok: a Sprite2D with its own `values`,
like `{ "color": "blue" }`. Layers are children of what they're placed on,
named after their slot.

```gdscript
$Korok.layer_at("face/nose").values["color"]   # "blue"
print($Korok.describe())
```

```
body: flying { "color": "blue" }, chosen
  face: lightgreen-maple {  }, chosen
    face/nose: nose { "color": "blue" }, default
```

`chosen`: picked by the player. `default`: put in by a slot.

## Properties, variants and tints

A property with `values` is a choice, picked per layer (`color`). A property
with a `type` is set once per instance (`grip`, `orientation`).

A choice changes the picture as either:

- Variant: one texture per value. Bodies use `variants: [color]`, so
  `{color}` in the texture path picks the file.
- Tint: one greyscale texture, multiplied by `color.tints.<value>`. Noses use
  `tint: color`.

`choices()` returns an instance's variants and tint, the keys its layers'
`values` can have.

## Other terms

- Group: an entry with `instances`. Fields beside `instances` apply to each
  instance, which can override them.
- Category: a group's path, like `body_part.face`. Slots accept categories.
- Slot: where one thing goes on a body or body part.
- Default: what a slot is filled with automatically. Takes its values from
  the body.
- Selectable: `false` keeps an instance out of the picker. Used by noses.
- Anchor: a `point` on the canvas and the `rotation` the art is painted at.
  A slot with a `position` puts the point there and turns the art to the
  slot's `rotation`. `grip` and `orientation` are anchors.
- Scale: size multiplier when placed by an anchor. Currently unused.

## Logging

`KorokLog` has `debug`, `info`, `warn` and `error`. Each line includes the
file, line and function:

```
[DEBUG korok.gd:308 _make_layer] nose: texture res://.../nose.png, tint a6cbc6
```

Set `KorokLog.level` to `Level.INFO` to hide debug, or `Level.OFF` for
nothing. `KorokLog.show_caller = false` drops the location. Defaults to DEBUG
in the editor, WARN in release.
