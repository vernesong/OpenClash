#!/usr/bin/lua

-- Run curl as gid 65534 so OpenClash output rules (which bypass the core's own
-- nogroup traffic) return early and the request uses the WAN directly.
local nixio = require("nixio")
local args = { "/usr/bin/curl" }
for i = 1, #arg do
    args[#args + 1] = arg[i]
end
if not nixio.setgid(65534) then
    os.exit(126)
end
nixio.exec(unpack(args))
