extends Control
## Scales the background and korok, which share one canvas, to fit this box.

@onready var _scene: Node2D = $Scene


func _ready() -> void:
  resized.connect(_fit)
  _fit()


func _fit() -> void:
  var canvas := KorokConfig.load_resources().canvas_size
  var fit := minf(size.x / canvas.x, size.y / canvas.y)
  _scene.scale = Vector2(fit, fit)
  _scene.position = size / 2
  KorokLog.debug("stage is %s, canvas drawn at %.2fx" % [size, fit])
