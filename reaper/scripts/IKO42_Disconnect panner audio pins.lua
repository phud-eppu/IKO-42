-- @description IKO42 - Disconnect audio pins of all Dolby Atmos Music Panners on the selected track
-- @version 1.0.0
-- @author Przemyslaw Danowski
-- @about
--   Clears all input and output pin mappings of every Dolby Atmos Music Panner on the
--   selected track, including panners inside FX containers (any nesting depth).
--   The panners keep sending object metadata to the Renderer; audio passes by them
--   unchanged (REAPER passes through channels a plug-in does not write to).
--   Tip: assign a keyboard shortcut in the Actions list. One undo step.

local function log(s) reaper.ShowConsoleMsg(s .. "\n") end
reaper.ClearConsole()

local tr = reaper.GetSelectedTrack(0, 0)
if not tr then log("Select the track with the decoder / panners first."); return end

local function isPanner(fx)
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  local _, orig = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_name")
  return (nm .. " " .. (orig or "")):lower():find("music panner") ~= nil
end

local function clearPins(fx)
  local _, nIn, nOut = reaper.TrackFX_GetIOSize(tr, fx)
  for p = 0, (nIn or 0) - 1 do reaper.TrackFX_SetPinMappings(tr, fx, 0, p, 0, 0) end
  for p = 0, (nOut or 0) - 1 do reaper.TrackFX_SetPinMappings(tr, fx, 1, p, 0, 0) end
  return nIn or 0, nOut or 0
end

-- visit every FX on the track, descending into FX containers at any depth (REAPER 7 addressing)
local function forEachFX(cb)
  local N = reaper.TrackFX_GetCount(tr)
  local function walk(parent, mult, count)
    for i = 0, count - 1 do
      local addr = parent + (i + 1) * mult
      local okc, cc = reaper.TrackFX_GetNamedConfigParm(tr, addr, "container_count")
      if okc and tonumber(cc) then walk(addr, mult * (count + 1), tonumber(cc)) else cb(addr) end
    end
  end
  for fx = 0, N - 1 do
    local okc, cc = reaper.TrackFX_GetNamedConfigParm(tr, fx, "container_count")
    if okc and tonumber(cc) then walk(0x2000000 + fx + 1, N + 1, tonumber(cc)) else cb(fx) end
  end
end

reaper.Undo_BeginBlock()
local done = 0
forEachFX(function(fx)
  if isPanner(fx) then
    local a, b = clearPins(fx); done = done + 1
    local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
    log(("%s: cleared %d in, %d out"):format(nm, a, b))
  end
end)
reaper.Undo_EndBlock("IKO42: disconnect Music Panner audio pins", -1)
log(("\nDone: %d panner(s)."):format(done))
