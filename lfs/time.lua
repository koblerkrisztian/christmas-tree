require("events")
require("settings")

Time = {}

local timeSynced = false
local offset = Settings.getTimeZone() * 3600

function Time.getLocalTime()
  if not timeSynced then return nil end
  
  return rtctime.epoch2cal(rtctime.get() + offset)
end

function Time.getUtcTime()
  if not timeSynced then return nil end

  return rtctime.epoch2cal(rtctime.get())
end

function Time.getTimeSynced()
  return timeSynced
end

function Time.getOffset()
  return offset
end

function Time.setAlarm(hours, minutes, callback)
  if not timeSynced then return false end

  local seconds = hours * 3600 + minutes * 60
  local utcSeconds = (seconds - offset) % (24 * 3600)
  local utcHours = utcSeconds / 3600
  local utcMinutes = (utcSeconds / 60) % 60
  cron.schedule(string.format("%d %d * * *", utcMinutes, utcHours), function(e)
    callback()
  end)

  return true
end

local syncTime
local function retrySync()
  tmr.create():alarm(5000, tmr.ALARM_SINGLE, function()
    syncTime()
  end)
end

function printTime()
  local t = Time.getLocalTime()
  print(string.format("%d.%d.%d %d:%d:%d (%d)", t.year, t.mon, t.day, t.hour, t.min, t.sec, t.wday))
end

function syncTime()
  local success = pcall(function()
    sntp.sync(nil, function(sec, usec, server, info)
      timeSynced = true
      Events.TimeSynced:post()
      printTime()
    end,
    function(error, info)
      print('time sync failed!', error, info)
      retrySync()
    end,
    1)
  end)
  if not success then retrySync() end
end


Events.ConnectedToInternet:subscribe(function()
  syncTime()
end)

return Time