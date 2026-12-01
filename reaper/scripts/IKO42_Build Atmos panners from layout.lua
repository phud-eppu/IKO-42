-- @description IKO42 - Build / update Dolby Atmos Music Panners from an AllRAD layout JSON
-- @version 1.0.0
-- @author Przemyslaw Danowski
-- @about
--   Reads an IEM AllRADecoder layout (.json) and configures Dolby Atmos Music Panner
--   instances on the selected track so that every loudspeaker becomes a static Atmos object.
--
--   * Atmos position per loudspeaker (IEM azimuth convention, + = left):
--       X = -sin(az)*cos(el)*100   Y = cos(az)*cos(el)*100   Z = sin(el)*100
--     Lower hemisphere is flattened to Z = 0 (Atmos has no negative Z).
--   * Channel n -> Atmos object n + OBJECT_OFFSET (default: channel 1 -> object 11).
--   * Uses panners already on the track, including panners inside FX containers
--     (any nesting depth). Missing instances are added at the top level of the track's
--     FX chain - move them into the container afterwards if you use one.
--   * Names instances "[1-2]", "[3-4]" ... ("NEG" suffix for lower-hemisphere pairs).
--   * Sets object numbers, manual elevation, disables sequencer and channel linking,
--     writes X/Y/Z for both objects of each instance and verifies them by read-back.
--   * Optionally disconnects all audio pins of the panners (metadata only).
--   Everything is one undo step.

------------------------------------------------------------------ settings
local PLUGIN            = "VST3: Dolby Atmos Music Panner (Dolby Laboratories)"
local OBJECT_OFFSET     = 10      -- channel 1 -> object 11 (inputs 1-10 = 7.1.2 bed)
local FLATTEN_LOWER     = true    -- el < 0 -> Z = 0
local ROUND             = true    -- round positions to integers
local REPLACE_EXISTING  = false   -- true = delete all top-level panners on the track first
local DISCONNECT_AUDIO  = true    -- true = disconnect all audio pins of the panners
local NEW_TRACK_NAME    = "Dolby Atmos OBJECTS"
local TOL               = 0.6     -- read-back tolerance

-- Dolby Atmos Music Panner v1.4.0 parameter indices (verified on macOS, Renderer 5.x)
local PI = {
  x = { 1, 28 }, y = { 2, 29 }, z = { 3, 30 },  -- object 1 / object 2 ("... R")
  obj = { 26, 27 },                             -- "Object 0" / "Object 1"
  elevEnable = 5, elevMode = 6, seqEnable = 7, linkEnabled = 32,
}
local EXPECT  = { [1] = "pan x", [28] = "pan x r", [26] = "object 0", [27] = "object 1" }
local OBJ_DIV = 129   -- normalized = object / 129; displayed value = object - 1

------------------------------------------------------------------ helpers
local function log(s) reaper.ShowConsoleMsg(s .. "\n") end
local function lc(s) return (s or ""):lower() end
local function num(s) return tonumber((s or ""):match("[-%d%.]+")) end
local function rnd(v) if ROUND then return math.floor(v + 0.5) end return v end
reaper.ClearConsole()

-- 1. read layout ----------------------------------------------------------------
local ok, path = reaper.GetUserFileNameForRead("", "Select AllRADecoder layout (.json)", "json")
if not ok then return end
local f = io.open(path, "r"); if not f then log("Cannot open " .. path); return end
local txt = f:read("*a"); f:close()
local ls = txt:match('"Loudspeakers"%s*:%s*(%b[])')
if not ls then log("No \"Loudspeakers\" array found in the file."); return end

local spk = {}
for blk in ls:gmatch("%b{}") do
  local az = tonumber(blk:match('"Azimuth"%s*:%s*([-%d%.eE+]+)'))
  local el = tonumber(blk:match('"Elevation"%s*:%s*([-%d%.eE+]+)'))
  local ch = tonumber(blk:match('"Channel"%s*:%s*(%d+)'))
  if az and el and ch and not blk:match('"IsImaginary"%s*:%s*true') then
    local a, e = math.rad(az), math.rad(el)
    local z = math.sin(e) * 100
    if FLATTEN_LOWER and z < 0 then z = 0 end
    spk[#spk + 1] = { ch = ch, az = az, el = el,
      x = rnd(-math.sin(a) * math.cos(e) * 100) + 0,
      y = rnd( math.cos(a) * math.cos(e) * 100) + 0,
      z = rnd(z) + 0 }
  end
end
table.sort(spk, function(p, q) return p.ch < q.ch end)
local N  = #spk
local NI = math.ceil(N / 2)
log(("Layout: %s\nLoudspeakers: %d -> panner instances: %d\n"):format(path, N, NI))
if N == 0 then return end

-- 2. track and panner instances -------------------------------------------------------
reaper.Undo_BeginBlock()
reaper.PreventUIRefresh(1)

local tr = reaper.GetSelectedTrack(0, 0)
if not tr then
  local idx = reaper.CountTracks(0)
  reaper.InsertTrackAtIndex(idx, true)
  tr = reaper.GetTrack(0, idx)
  reaper.GetSetMediaTrackInfo_String(tr, "P_NAME", NEW_TRACK_NAME, true)
  log("Created track: " .. NEW_TRACK_NAME)
end
local _, tname = reaper.GetTrackName(tr)
log("Track: " .. tname)

local function isPanner(fx)
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  local _, orig = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_name")
  return (lc(nm) .. " " .. lc(orig)):find("music panner") ~= nil
end

if REPLACE_EXISTING then
  for fx = reaper.TrackFX_GetCount(tr) - 1, 0, -1 do
    if isPanner(fx) then reaper.TrackFX_Delete(tr, fx) end
  end
end

-- collect panners: top level and inside containers (REAPER 7 addressing)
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

-- (container addresses depend on the FX counts, so collect again after adding instances)
local function collectPanners()
  local list = {}
  forEachFX(function(fx) if isPanner(fx) then list[#list + 1] = fx end end)
  return list
end

local existing = #collectPanners()
for _ = existing + 1, NI do
  local fx = reaper.TrackFX_AddByName(tr, PLUGIN, false, -1)
  if fx < 0 then
    log("!! Could not add plug-in: " .. PLUGIN .. "  (check the exact name in the FX browser)")
    reaper.PreventUIRefresh(-1); reaper.Undo_EndBlock("IKO42: build panners (aborted)", -1)
    return
  end
  reaper.TrackFX_Show(tr, fx, 2)   -- keep the window closed
end
local pans = collectPanners()
log(("Panners on track: found %d, added %d\n"):format(existing, #pans - existing))
if #pans > NI then
  log(("Note: %d panner instance(s) more than needed - the extra ones were left unchanged."):format(#pans - NI))
end

-- 3. configure each instance -----------------------------------------------------
local function pname(fx, p) local _, n = reaper.TrackFX_GetParamName(tr, fx, p, ""); return lc(n) end
local function setNorm(fx, p, v) reaper.TrackFX_SetParamNormalized(tr, fx, p, math.min(1, math.max(0, v))) end
local function readNum(fx, p) local _, s = reaper.TrackFX_GetFormattedParamValue(tr, fx, p, ""); return num(s) end

-- fallback: bisection on the displayed value (in case the parameter mapping is not linear)
local function setDisplayed(fx, p, want, lo, hi)
  setNorm(fx, p, (want - lo) / (hi - lo))
  local v = readNum(fx, p)
  if v and math.abs(v - want) <= TOL then return true, v end
  local a, b = 0.0, 1.0
  setNorm(fx, p, a); local va = readNum(fx, p)
  setNorm(fx, p, b); local vb = readNum(fx, p)
  if not (va and vb) or va == vb then return false, v end
  local inc = vb > va
  for _ = 1, 40 do
    local m = (a + b) / 2
    setNorm(fx, p, m)
    local vm = readNum(fx, p)
    if not vm then return false end
    if math.abs(vm - want) <= TOL then return true, vm end
    if (vm < want) == inc then a = m else b = m end
  end
  return false, readNum(fx, p)
end

local function clearPins(fx)
  local _, nIn, nOut = reaper.TrackFX_GetIOSize(tr, fx)
  for p = 0, (nIn or 0) - 1 do reaper.TrackFX_SetPinMappings(tr, fx, 0, p, 0, 0) end
  for p = 0, (nOut or 0) - 1 do reaper.TrackFX_SetPinMappings(tr, fx, 1, p, 0, 0) end
end

local okN, badN = 0, 0
for i = 1, NI do
  local fx = pans[i]
  local s1, s2 = spk[2 * i - 1], spk[2 * i]
  local neg = (s1.el < 0) or (s2 and s2.el < 0)
  local name = s2 and ("[%d-%d]"):format(s1.ch, s2.ch) or ("[%d]"):format(s1.ch)
  if neg then name = name .. " NEG" end
  reaper.TrackFX_SetNamedConfigParm(tr, fx, "renamed_name", name)

  -- make sure the parameter indices match this plug-in version
  local layoutOK = true
  for p, want in pairs(EXPECT) do
    if pname(fx, p) ~= want then
      log(("!! %s: parameter [%d] is '%s', expected '%s' - different plug-in version? skipped")
        :format(name, p, pname(fx, p), want))
      layoutOK = false
    end
  end

  if layoutOK then
    setNorm(fx, PI.elevEnable, 1)   -- elevation on
    setNorm(fx, PI.elevMode, 0)     -- manual
    setNorm(fx, PI.seqEnable, 0)    -- sequencer off
    setNorm(fx, PI.linkEnabled, 0)  -- channel link off
    if DISCONNECT_AUDIO then clearPins(fx) end

    for k, s in ipairs({ s1, s2 }) do
      if s then
        local obj = s.ch + OBJECT_OFFSET
        setNorm(fx, PI.obj[k], obj / OBJ_DIV)   -- object number first
        local gotObj = readNum(fx, PI.obj[k])
        local good = (gotObj == obj - 1)
        local msg = { ("obj=%s"):format(gotObj and (gotObj + 1) or "?") .. (good and "" or " !!") }
        for _, a in ipairs({ "x", "y", "z" }) do
          local p, want = PI[a][k], s[a]
          setNorm(fx, p, a == "z" and want / 100 or (want + 100) / 200)
          local got = readNum(fx, p)
          local r = got and math.abs(got - want) <= TOL
          if not r then r, got = setDisplayed(fx, p, want, a == "z" and 0 or -100, 100) end
          msg[#msg + 1] = ("%s=%s%s"):format(a:upper(), tostring(got), r and "" or (" !! (wanted " .. want .. ")"))
          good = good and r
        end
        log(("%s %-11s object %d  ch %d (az %.1f, el %.1f): %s"):format(
          good and "OK" or "!!", name, obj, s.ch, s.az, s.el, table.concat(msg, "  ")))
        if good then okN = okN + 1 else badN = badN + 1 end
      end
    end
  else
    badN = badN + 1
  end
end

reaper.PreventUIRefresh(-1)
reaper.Undo_EndBlock("IKO42: build Atmos panners from layout", -1)

log(("\nDone. Objects OK: %d, problems: %d"):format(okN, badN))
if N % 2 == 1 then log("Odd number of loudspeakers: the second object of the last instance is unused.") end
