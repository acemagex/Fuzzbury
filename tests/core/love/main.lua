-- Started by tools/test-core.js with the folder of the repository.
function love.load(args)
  FUZZBURY_ROOT = args[1]
  local fine, failed = xpcall(function() return dofile(FUZZBURY_ROOT .. "/tests/core/run.lua") end, debug.traceback)
  if not fine then print(failed) end
  io.flush()
  os.exit(fine and failed == 0 and 0 or 1)
end
