-- The scripts in scripts/, as text. They run on the session's host, which may
-- be another machine without these files, so they are handed over as arguments
-- and not by their paths.
local dir = debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])") .. "scripts/"

return setmetatable({}, { __index = function(_, name)
  local file = assert(io.open(dir .. name))
  local text = file:read("*a")
  file:close()
  return text
end })
