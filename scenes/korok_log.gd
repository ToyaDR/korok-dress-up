class_name KorokLog
## Levelled logging with the caller's location:
##
##   [DEBUG korok.gd:178 _make_layer] face: texture res://...
##
## [codeblock]
## KorokLog.level = KorokLog.Level.INFO   # hide DEBUG
## KorokLog.level = KorokLog.Level.OFF    # silence
## [/codeblock]
## Defaults to DEBUG in debug builds, WARN in release. WARN and ERROR also go
## to the debugger's Errors tab. get_stack() is empty in release builds, so
## the location is left out there.

enum Level { DEBUG, INFO, WARN, ERROR, OFF }

static var level: Level = Level.DEBUG if OS.is_debug_build() else Level.WARN

## False drops the file, line and function.
static var show_caller := true

## WARN and ERROR use push_warning and push_error so the debugger shows them
## with a stack trace.
static var _writers: Dictionary[Level, Callable] = {
  Level.DEBUG: func(line: String) -> void: print(line),
  Level.INFO: func(line: String) -> void: print(line),
  Level.WARN: func(line: String) -> void: push_warning(line),
  Level.ERROR: func(line: String) -> void: push_error(line),
}


static func debug(message: String) -> void:
  _write(Level.DEBUG, message)


static func info(message: String) -> void:
  _write(Level.INFO, message)


static func warn(message: String) -> void:
  _write(Level.WARN, message)


static func error(message: String) -> void:
  _write(Level.ERROR, message)


static func _write(message_level: Level, message: String) -> void:
  if message_level < level:
    return

  var tag: String = Level.keys()[message_level]
  if show_caller:
    tag += _caller()

  _writers[message_level].call("[%s] %s" % [tag, message])


## The function that called debug, info, warn or error, as
## " korok.gd:178 _make_layer".
static func _caller() -> String:
  var stack := get_stack()
  if stack.size() < 4:
    return ""

  var frame: Dictionary = stack[3]
  return " %s:%d %s" % [String(frame.source).get_file(), frame.line, frame.function]
