ipc = require("hs.ipc")
ipc.cliInstall()

hs.autoLaunch(false)

hs.keycodes.log.setLogLevel("error")
hs.hotkey.setLogLevel("warning")

local resolvedInit = hs.fs.pathToAbsolute(hs.configdir .. "/init.lua")
local configRoot = resolvedInit and resolvedInit:match("^(.*)/") or hs.configdir

local function reloadOnConfigChange(paths)
    for _, path in ipairs(paths) do
        if not path:find("/%.", #configRoot + 1) then
            hs.reload()
            return
        end
    end
end

configWatcher = hs.pathwatcher.new(configRoot, reloadOnConfigChange):start()

local ok, err = pcall(dofile, hs.configdir .. "/app.lua")
if not ok then
    hs.notify.new({ title = "Hammerspoon config error", informativeText = tostring(err) }):send()
    hs.console.printStyledtext("Hammerspoon config error: " .. tostring(err))
end
