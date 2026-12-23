-- Run: lua5.1 tests/run.lua   (from the addon folder)
local M = dofile((arg[0]:match("^(.*)run%.lua$") or "./") .. "mock_wow.lua")
local T = { M = M }
local tests, failed = {}, 0
function T.test(name, fn) tests[#tests + 1] = { name = name, fn = fn } end
function T.eq(a, b, msg) if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
function T.ok(v, msg) if not v then error(msg or "expected true", 2) end end
_G.T = T
local dir = arg[0]:match("^(.*)run%.lua$") or "./"
for _, f in ipairs({ "test_core.lua", "test_ui.lua", "test_profiles.lua", "test_locale.lua", "test_release.lua" }) do
  assert(loadfile(dir .. f))() -- a broken test file must stop the run, not shorten it
end
for _, t in ipairs(tests) do
  local ok, err = xpcall(t.fn, function(e) return os.getenv("TRACE") and debug.traceback(e) or e end)
  if ok then io.write("ok   ", t.name, "\n") else failed = failed + 1; io.write("FAIL ", t.name, "\n     ", tostring(err), "\n") end
end
-- raise it with the suite: fewer tests than this means some were lost
local MIN_TESTS = 328
if #tests < MIN_TESTS then failed = failed + 1; io.write("FAIL only ", #tests, " tests, expected at least ", MIN_TESTS, "\n") end
io.write(("\n%d tests, %d failed\n"):format(#tests, failed))
os.exit(failed == 0 and 0 or 1)
