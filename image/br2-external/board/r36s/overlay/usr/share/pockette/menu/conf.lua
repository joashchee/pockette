function love.conf(t)
  t.version = "11.5"
  t.window.title = "Pockette"
  t.window.width, t.window.height = 640, 480
  t.window.vsync = 1
  t.modules.audio, t.modules.sound = false, false -- the cues and the games own the sound card
  t.modules.physics, t.modules.video = false, false
end
