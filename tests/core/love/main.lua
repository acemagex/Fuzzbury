-- Started by tools/test-core.js with the file that holds the tests.
function love.load(args)
  local fine, why = xpcall(function() dofile(args[1]) end, debug.traceback)
  if not fine then print(why) end
  io.flush()
  os.exit(fine and 0 or 1)
end
