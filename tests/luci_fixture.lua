-- Bootstrap real LuCI CBI from a CLI process without a web request.
L = L or {
    ctx = {},
    http = {formvalue=function() end, formvaluetable=function() return {} end},
    dispatcher = {lang="en", build_url=function(...) return "/" .. table.concat({...}, "/") end},
    write = function() end
}

local model = require "luci.model.uci"
local uci = require "uci"
model.cursor = function(...)
    local cursor = uci.cursor(...)
    local methods = getmetatable(cursor).__index
    methods.tset = methods.tset or function(self, config, section, values)
        for name, value in pairs(values) do
            if not self:set(config, section, name, value) then return false end
        end
        return true
    end
    return cursor
end
