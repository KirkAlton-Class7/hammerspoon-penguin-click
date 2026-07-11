-- Penguin Click for macOS using Hammerspoon.
--
-- Select text with the mouse to capture it into an independent in-memory
-- primary selection. Middle-click pastes that primary selection without
-- permanently replacing the normal macOS clipboard.

local M = {}
M.name = "PenguinClick"
M.version = "1.0"
M.author = "Kirk"
M.license = "MIT"

-- ---------------------------------------------------------------------------
-- Configuration
-- ---------------------------------------------------------------------------

local copyDelay = 0.18
local pasteRestoreDelay = 0.08
local copyTimeout = 0.80
local dragThreshold = 6
local captureDebounce = 0.18
local enableDebug = false
local debugAlerts = false
local debugLogFile = os.getenv("HOME") .. "/.hammerspoon/penguin_click.log"
local sourcePath = debug.getinfo(1, "S").source
local spoonDir = sourcePath:match("^@(.*/)")
local menuIconPath = spoonDir .. "assets/penguin-click-icon.png"
local menuIconRetinaPath = spoonDir .. "assets/penguin-click-icon@2x.png"
local showMenubarIcon = true
local pasteMethod = "clipboard"
local middleMouseButtonNumbers = { 2 }

local ignoredApps = {
  "1Password",
  "KeePassXC",
  "Proton Authenticator",
  "KeyKeeper",
}

-- ---------------------------------------------------------------------------
-- State
-- ---------------------------------------------------------------------------

local primarySelection = nil
local primarySelectionPreview = ""
local isCapturing = false
local isPasting = false
local leftMouseDownPoint = nil
local leftMouseDragged = false
local lastCaptureAt = 0
local selectionTap = nil
local middleClickTap = nil
local menu = nil

local pasteboard = hs.pasteboard
local eventtap = hs.eventtap
local event = hs.eventtap.event
local eventTypes = event.types
local eventProperties = event.properties

-- ---------------------------------------------------------------------------
-- Logging and small helpers
-- ---------------------------------------------------------------------------

--- Writes debug output only when enableDebug is true.
local function debugLog(message)
  if enableDebug then
    local line = string.format("[penguin-click] %s", message)
    hs.printf("%s", line)

    local file = io.open(debugLogFile, "a")
    if file then
      file:write(os.date("%Y-%m-%d %H:%M:%S "), line, "\n")
      file:close()
    end
  end
end

--- Shows a debug notification only when enableDebug is true.
local function debugNotify(title, message)
  if enableDebug and debugAlerts then
    hs.notify.new({ title = title, informativeText = message }):send()
  end
end

--- Shows a short on-screen debug alert only when debug alerts are enabled.
local function debugAlert(message)
  if enableDebug and debugAlerts then
    hs.alert.show(message, 1.2)
  end
end

--- Returns true when a button number is configured for Penguin Click paste.
local function isMiddleMouseButton(buttonNumber)
  for _, configuredButtonNumber in ipairs(middleMouseButtonNumbers) do
    if buttonNumber == configuredButtonNumber then
      return true
    end
  end

  return false
end

--- Returns true when a Lua table has at least one key.
local function tableHasValues(value)
  if type(value) ~= "table" then
    return false
  end

  for _ in pairs(value) do
    return true
  end

  return false
end

--- Builds a compact one-line preview for menu/debug display.
local function previewText(value)
  if type(value) ~= "string" or value == "" then
    return ""
  end

  local preview = value:gsub("%s+", " ")
  if #preview > 80 then
    preview = preview:sub(1, 77) .. "..."
  end
  return preview
end

--- Returns true when the active application should not be inspected.
local function shouldIgnoreApplication()
  local app = hs.application.frontmostApplication()
  local appName = app and app:name() or ""

  for _, ignoredName in ipairs(ignoredApps) do
    if appName == ignoredName then
      debugLog("Ignored application: " .. appName)
      return true
    end
  end

  if eventtap.isSecureInputEnabled() then
    debugLog("Secure Input enabled; skipping capture.")
    return true
  end

  return false
end

-- ---------------------------------------------------------------------------
-- Clipboard preservation
-- ---------------------------------------------------------------------------

--- Saves the current pasteboard as completely as Hammerspoon allows.
local function saveClipboard()
  local snapshot = {
    string = nil,
    allData = nil,
    hadString = false,
    hadAllData = false,
  }

  local okString, currentString = pcall(pasteboard.getContents)
  if okString and currentString ~= nil then
    snapshot.string = currentString
    snapshot.hadString = true
  end

  local okData, allData = pcall(pasteboard.readAllData)
  if okData and tableHasValues(allData) then
    snapshot.allData = allData
    snapshot.hadAllData = true
  end

  return snapshot
end

--- Restores a previously saved pasteboard snapshot.
local function restoreClipboard(snapshot)
  if not snapshot then
    return false
  end

  if snapshot.hadAllData then
    local ok = pcall(pasteboard.writeAllData, snapshot.allData)
    if not ok then
      ok = pcall(pasteboard.writeAllData, nil, snapshot.allData)
    end
    if ok then
      debugLog("Clipboard restored from raw data.")
      return true
    end
  end

  if snapshot.hadString then
    local ok = pasteboard.setContents(snapshot.string)
    if ok then
      debugLog("Clipboard restored from string fallback.")
    end
    return ok
  end

  pasteboard.clearContents()
  debugLog("Clipboard restored to empty state.")
  return true
end

-- ---------------------------------------------------------------------------
-- Primary selection capture and paste
-- ---------------------------------------------------------------------------

--- Applies the menubar icon and tooltip, falling back to text if the icon fails.
local function setMenuAppearance()
  if not menu then
    return
  end

  local iconPath = hs.fs.attributes(menuIconRetinaPath) and menuIconRetinaPath or menuIconPath

  if hs.fs.attributes(iconPath) then
    local icon = hs.image.imageFromPath(iconPath)
    if icon then
      icon:setSize({ w = 18, h = 18 })
    end

    menu:setTitle(nil)
    menu:setIcon(icon or iconPath, true)
  else
    menu:setIcon(nil)
    menu:setTitle("P")
  end

  if primarySelectionPreview ~= "" then
    menu:setTooltip("Penguin Click: " .. primarySelectionPreview)
  else
    menu:setTooltip("Penguin Click")
  end
end

--- Stores a non-empty copied string as the primary selection.
local function updatePrimarySelection(copiedText)
  if type(copiedText) ~= "string" or copiedText == "" then
    debugLog("Copy failed or produced empty text.")
    return false
  end

  primarySelection = copiedText
  primarySelectionPreview = previewText(copiedText)
  debugLog("Selection captured: " .. primarySelectionPreview)
  debugNotify("Penguin Click captured", primarySelectionPreview)

  if menu then
    setMenuAppearance()
  end

  return true
end

--- Captures the current selected text by briefly issuing Cmd+C.
local function captureSelection()
  if isCapturing or isPasting then
    debugLog("Capture skipped; busy.")
    return
  end

  if shouldIgnoreApplication() then
    return
  end

  local now = hs.timer.secondsSinceEpoch()
  if now - lastCaptureAt < captureDebounce then
    debugLog("Capture skipped by debounce.")
    return
  end
  lastCaptureAt = now

  isCapturing = true
  local clipboardSnapshot = saveClipboard()
  local beforeChangeCount = pasteboard.changeCount()

  debugLog("Capturing selection with Cmd+C.")
  eventtap.keyStroke({ "cmd" }, "c", 0)

  pasteboard.callbackWhenChanged(copyTimeout, function(changed)
    local copiedText = nil

    if changed or pasteboard.changeCount() ~= beforeChangeCount then
      copiedText = pasteboard.getContents()
    else
      debugLog("Copy timed out or clipboard did not change.")
    end

    restoreClipboard(clipboardSnapshot)
    updatePrimarySelection(copiedText)
    isCapturing = false
  end)
end

--- Pastes the primary selection via a temporary clipboard swap.
local function pastePrimarySelection()
  if type(primarySelection) ~= "string" or primarySelection == "" then
    debugLog("Paste skipped; primary selection is empty.")
    debugAlert("Penguin Click selection is empty")
    return
  end

  if isPasting then
    debugLog("Paste skipped; already pasting.")
    return
  end

  isPasting = true
  debugLog("Pasting primary selection.")

  if pasteMethod == "keystrokes" then
    eventtap.keyStrokes(primarySelection)
    isPasting = false
    return
  end

  local clipboardSnapshot = saveClipboard()
  if not pasteboard.setContents(primarySelection) then
    debugLog("Paste failed; could not set clipboard.")
    isPasting = false
    return
  end

  eventtap.keyStroke({ "cmd" }, "v", 0)

  hs.timer.doAfter(pasteRestoreDelay, function()
    restoreClipboard(clipboardSnapshot)
    isPasting = false
    debugLog("Primary selection pasted.")
  end)
end

--- Handles middle-button events and swallows them when pasting.
local function handleMiddleClick(eventObject)
  local buttonNumber = eventObject:getProperty(eventProperties.mouseEventButtonNumber)

  if enableDebug then
    debugLog("Mouse button event: " .. tostring(buttonNumber))
    debugAlert("Mouse button: " .. tostring(buttonNumber))
  end

  if not isMiddleMouseButton(buttonNumber) then
    return false
  end

  local eventType = eventObject:getType()
  if eventType == eventTypes.otherMouseDown then
    debugLog("Middle click detected.")
    pastePrimarySelection()
  end

  return true
end

-- ---------------------------------------------------------------------------
-- Event taps
-- ---------------------------------------------------------------------------

--- Starts watching mouse drags for selection capture.
local function startSelectionTap()
  selectionTap = eventtap.new({
    eventTypes.leftMouseDown,
    eventTypes.leftMouseDragged,
    eventTypes.leftMouseUp,
  }, function(eventObject)
    local eventType = eventObject:getType()

    if eventType == eventTypes.leftMouseDown then
      leftMouseDownPoint = eventObject:location()
      leftMouseDragged = false
      return false
    end

    if eventType == eventTypes.leftMouseDragged and leftMouseDownPoint then
      local currentPoint = eventObject:location()
      local dx = currentPoint.x - leftMouseDownPoint.x
      local dy = currentPoint.y - leftMouseDownPoint.y
      if ((dx * dx) + (dy * dy)) >= (dragThreshold * dragThreshold) then
        leftMouseDragged = true
      end
      return false
    end

    if eventType == eventTypes.leftMouseUp then
      local clickState = eventObject:getProperty(eventProperties.mouseEventClickState) or 0
      if leftMouseDragged or clickState >= 2 then
        debugLog("Selection gesture detected; scheduling capture.")
        hs.timer.doAfter(copyDelay, captureSelection)
      end

      leftMouseDownPoint = nil
      leftMouseDragged = false
      return false
    end

    return false
  end)

  selectionTap:start()
end

--- Starts watching middle-click events for primary-selection paste.
local function startMiddleClickTap()
  middleClickTap = eventtap.new({
    eventTypes.otherMouseDown,
    eventTypes.otherMouseUp,
  }, handleMiddleClick)

  middleClickTap:start()
end

-- ---------------------------------------------------------------------------
-- Menu and hotkeys
-- ---------------------------------------------------------------------------

--- Clears the current primary selection.
function M.clear()
  primarySelection = nil
  primarySelectionPreview = ""
  debugLog("Primary selection cleared.")
  debugNotify("Penguin Click cleared", "")

  if menu then
    setMenuAppearance()
  end
end

--- Shows the current primary selection preview.
function M.inspect()
  local message = primarySelectionPreview
  if message == "" then
    message = "(empty)"
  end

  hs.alert.show("Penguin Click: " .. message)
end

--- Toggles debug logging and visible diagnostics.
function M.toggleDebug()
  enableDebug = not enableDebug
  hs.alert.show("Penguin Click debug: " .. tostring(enableDebug))
  debugLog("Debug toggled: " .. tostring(enableDebug))
end

--- Creates a small menu bar control for visibility and debugging.
local function setupMenu()
  if not showMenubarIcon then
    return
  end

  menu = hs.menubar.new()
  if not menu then
    return
  end

  setMenuAppearance()
  menu:setMenu(function()
    return {
      { title = "Penguin Click: " .. (primarySelectionPreview ~= "" and primarySelectionPreview or "(empty)"), disabled = true },
      { title = "Paste Penguin Click Text", fn = pastePrimarySelection },
      { title = "Clear Penguin Click Text", fn = M.clear },
      { title = "Inspect Penguin Click Text", fn = M.inspect },
      { title = "Capture Current Selection", fn = captureSelection },
      { title = "Toggle Debug", fn = M.toggleDebug },
      { title = "Debug: " .. tostring(enableDebug), disabled = true },
      { title = "Debug Log: " .. debugLogFile, disabled = true },
    }
  end)
end

--- Binds optional utility hotkeys.
local function setupHotkeys()
  hs.hotkey.bind({ "cmd", "alt", "ctrl" }, "C", M.clear)
  hs.hotkey.bind({ "cmd", "alt", "ctrl" }, "I", M.inspect)
end

-- ---------------------------------------------------------------------------
-- Public lifecycle
-- ---------------------------------------------------------------------------

--- Starts the primary-selection workflow.
function M.start()
  if selectionTap and selectionTap:isEnabled() then
    return M
  end

  startSelectionTap()
  startMiddleClickTap()
  setupMenu()
  setupHotkeys()
  debugLog("Penguin Click enabled.")

  return M
end

--- Stops the primary-selection workflow.
function M.stop()
  if selectionTap then
    selectionTap:stop()
  end

  if middleClickTap then
    middleClickTap:stop()
  end

  debugLog("Penguin Click disabled.")
  return M
end

--- Returns the current primary selection as plain text.
function M.get()
  return primarySelection
end

return M
