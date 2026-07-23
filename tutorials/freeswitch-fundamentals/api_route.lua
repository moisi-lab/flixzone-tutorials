-- api_route.lua
-- Look up routing information from a REST API

local api = require("socket.http")
local json = require("cjson")

-- Get call info
local caller = session:getVariable("caller_id_number")
local dest = session:getVariable("destination_number")

-- Call external API
local url = string.format(
    "http://127.0.0.1:8080/api/route?caller=%s&dest=%s",
    caller, dest
)

local response, code = api.request(url)

if code == 200 and response then
    local data = json.decode(response)

    if data.action == "bridge" then
        session:setVariable("effective_caller_id_number", data.caller_id or caller)
        session:execute("bridge", data.target)
    elseif data.action == "voicemail" then
        session:execute("voicemail", "default " .. data.domain .. " " .. data.mailbox)
    elseif data.action == "reject" then
        session:execute("respond", "403")
    end
else
    -- API unavailable — fallback to default routing
    session:execute("transfer", "1009 XML default")
end
