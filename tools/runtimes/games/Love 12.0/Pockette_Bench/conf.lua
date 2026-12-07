-- Pockette_Bench for LÖVE (docs/RUNTIMES.md, "The benchmark games"). Original, public domain (CC0).
function love.conf(t)
  t.identity = "pockette_bench"
  t.window.title = "Pockette Bench"
  t.window.width = 640
  t.window.height = 480
  t.window.vsync = 1
  t.modules.physics = false
end
