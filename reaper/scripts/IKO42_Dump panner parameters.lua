-- @description IKO42 - Dump all parameters of the first Dolby Atmos Music Panner on the selected track
-- @version 1.0.0
-- @author Przemyslaw Danowski
-- @about
--   Read-only diagnostics. Prints name, displayed value and normalized value of every
--   parameter of the first Music Panner found on the selected track (top level or inside
--   FX containers, any depth) and writes them to IKO42_panner_params.txt in the project folder.
--   Use it to check the parameter indices after a Music Panner update.

reaper.ClearConsole()
local out = {}
local function log(s) out[#out + 1] = s; reaper.ShowConsoleMsg(s .. "\n") end

local tr = reaper.GetSelectedTrack(0, 0)
if not tr then log("Select the track with the panners first."); return end

local function isPanner(fx)
  local _, nm = reaper.TrackFX_GetFXName(tr, fx, "")
  local _, orig = reaper.TrackFX_GetNamedConfigParm(tr, fx, "fx_name")
  return (nm .. " " .. (orig or "")):lower():find("music panner") ~= nil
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

local target
forEachFX(function(fx) if not target and isPanner(fx) then target = fx end end)
if not target then log("No Dolby Atmos Music Panner found on the selected track."); return end

local _, nm = reaper.TrackFX_GetFXName(tr, target, "")
local _, ren = reaper.TrackFX_GetNamedConfigParm(tr, target, "renamed_name")
local np = reaper.TrackFX_GetNumParams(tr, target)
log(("'%s' (%s), %d parameters"):format(ren or "", nm, np))
for p = 0, np - 1 do
  local _, pn = reaper.TrackFX_GetParamName(tr, target, p, "")
  local _, fv = reaper.TrackFX_GetFormattedParamValue(tr, target, p, "")
  local nv = reaper.TrackFX_GetParamNormalized(tr, target, p)
  log(("[%d]\t%s\t= %s\t(norm %.4f)"):format(p, pn, fv, nv))
end

local path = reaper.GetProjectPath("") .. "/IKO42_panner_params.txt"
local f = io.open(path, "w")
if f then f:write(table.concat(out, "\n")); f:close(); log("\nSaved: " .. path) end
