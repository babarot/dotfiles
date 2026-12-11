-- Started by run.sh, from this directory.
package.path = "./?.lua;../lua/?.lua;../lua/?/init.lua;" .. package.path

local files = { ... }
if #files == 0 then files = { "facts", "pickers", "actions", "claude_pane" } end

local passed, failed = 0, 0
function test(name, run)
  local ok, err = xpcall(run, function(e) return type(e) == "string" and debug.traceback(e, 2) or tostring(e) end)
  if ok then passed = passed + 1 else failed = failed + 1 end
  print((ok and "ok    " or "FAIL  ") .. name)
  if not ok then print("      " .. err:gsub("\n", "\n      ")) end
end

for _, file in ipairs(files) do
  print("# " .. file)
  dofile(file .. ".lua")
end
print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
