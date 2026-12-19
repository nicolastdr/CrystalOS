# Crystal Utilities API 1.0

The utilities library is loaded automatically for applications executed by the Crystal OS application runtime.

```lua
return function(crystal)
  local utils = crystal.utils
  -- Your application code
end
```

## Virtual keyboard

`utils.keyboard(title, prefilledText, options)` opens the on-screen keyboard and returns the entered string, or `nil` when cancelled.

- `title`: text shown in the top bar.
- `prefilledText`: initial editable text.
- `options.label`: instruction shown above the input.
- `options.placeholder`: text shown when the input is empty.
- `options.maxLength`: maximum number of characters (default 120).
- `options.numeric`: show a numeric keypad.
- `options.allowSpace`: allow the space key (default true).
- `options.allowEmpty`: permit confirming an empty value (default true).
- `options.emptyMessage`: validation message when empty input is disallowed.
- `options.subtitle`: small text shown in the header.

Example:

```lua
local playerName = utils.keyboard(
  "PLAYER NAME",
  "Player",
  {label="Enter a display name", maxLength=24, allowEmpty=false}
)
if playerName then
  -- Continue with the value
end
```

Numeric input:

```lua
local amount = utils.number("QUANTITY", 1, {min=1, max=64})
```

`utils.input` is an alias for `utils.keyboard`. The runtime also exposes the keyboard through `crystal.ui.ask(title, prefilledText, options)` for compatibility with existing apps.

## Animation helpers

- `utils.clamp(value, min, max)`
- `utils.lerp(from, to, progress)`
- `utils.ease(progress, "in" | "out" | "inOut" | "smooth")`
- `utils.pulse(min, max, speed)`: time-based oscillating value.
- `utils.colorCycle(palette, speed)`: current palette color.
- `utils.animate(duration, fps, callback, easing)`: calls `callback(progress, easedProgress)` until complete.
- `utils.tween(from, to, duration, callback, easing, fps)`: calls `callback(currentValue, progress)`.
- `utils.typewriter(text, x, y, speed, color)`
- `utils.progress(x, y, width, percent, caption, color)`
- `utils.spinner(x, y, label, frame)`

Example:

```lua
utils.tween(0, 100, 1.2, function(value)
  utils.progress(2, 8, 24, value, "LOADING")
end, "smooth", 20)
```

Animation callbacks run in the application thread. Keep them short and avoid long blocking work inside a frame callback.

## Debugging

Each application receives its own log at `/CrystalOS/logs/apps/<app-id>.log`.

- `utils.debug.log(level, ...)`
- `utils.debug.info(...)`
- `utils.debug.warn(...)`
- `utils.debug.error(...)`
- `utils.debug.read()`
- `utils.debug.clear()`
- `utils.debug.inspect(value)`
- `utils.debug.dump(label, value)`
- `utils.debug.assert(condition, message)`
- `utils.debug.try(function, ...)`
- `utils.debug.benchmark(function, ...)`

`try` returns success, the function result (or error), and elapsed seconds. `benchmark` returns the function result, an error when it failed, and elapsed seconds.

## General notes

- The API is namespaced under `crystal.utils`.
- The module is installed automatically by the Crystal OS installer/updater.
- The virtual keyboard uses standard CC:Tweaked monitor touch and mouse events.
- This is a Screen Mode-oriented API; it does not require DirectGPU, CC Graphics, or modifications to CC:Tweaked.
