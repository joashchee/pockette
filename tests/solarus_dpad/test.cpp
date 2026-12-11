// A virtual pad like the R36S's (17 buttons, no hat, D-pad on buttons 8-11) through pockette_dpad.h: hat events and hat readings.
#include "pockette_dpad.h"
#include <cstdio>
#include <cstring>
static int fail = 0;
static void chk(const char* what, bool ok) { std::printf("%s %s\n", ok ? "ok  " : "FAIL", what); if (!ok) fail = 1; }
// set a button, pass the events through the header as Solarus does, return the last hat value reported (-1: none)
static int press(SDL_Joystick* js, int b, int down) {
  SDL_JoystickSetVirtualButton(js, b, down); SDL_JoystickUpdate();
  SDL_Event e; int hat = -1;
  for (int frame = 0; frame < 2; ++frame)   // an event queued while polling comes in the next frame's poll
    while (SDL_PollEvent(&e)) {
      if (e.type == SDL_JOYBUTTONDOWN || e.type == SDL_JOYBUTTONUP) pockette_dpad::button(e);
      else if (e.type == SDL_JOYHATMOTION) hat = e.jhat.value;
    }
  return hat;
}
int main() {
  SDL_SetHint(SDL_HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1");
  if (SDL_Init(SDL_INIT_JOYSTICK | SDL_INIT_EVENTS) != 0) { std::printf("FAIL SDL_Init %s\n", SDL_GetError()); return 1; }
  int i = SDL_JoystickAttachVirtual(SDL_JOYSTICK_TYPE_UNKNOWN, 4, 17, 0);
  char guid[64]; SDL_JoystickGetGUIDString(SDL_JoystickGetDeviceGUID(i), guid, sizeof guid);
  std::memcpy(guid + 4, "0000", 4);   // SDL looks a mapping up without the name's CRC too (pockette-run-game gives both)
  char map[512]; std::snprintf(map, sizeof map, "%s,R36S,a:b1,b:b0,dpup:b8,dpdown:b9,dpleft:b10,dpright:b11,start:b13,back:b12,", guid);
  SDL_InitSubSystem(SDL_INIT_GAMECONTROLLER);
  SDL_GameControllerAddMapping(map);
  chk("SDL takes the mapping", SDL_IsGameController(i));
  SDL_Joystick* js = SDL_JoystickOpen(i);
  SDL_PumpEvents(); SDL_FlushEvents(SDL_FIRSTEVENT, SDL_LASTEVENT);
  pockette_dpad::look(i, js);
  chk("a pad with no hat and four D-pad buttons is taken", pockette_dpad::state.pad == SDL_JoystickInstanceID(js));
  chk("the mapping names buttons 8 up, 11 right, 9 down, 10 left", pockette_dpad::state.button[0] == 8 && pockette_dpad::state.button[1] == 11 && pockette_dpad::state.button[2] == 9 && pockette_dpad::state.button[3] == 10);
  chk("up pressed: hat up", press(js, 8, 1) == SDL_HAT_UP);
  chk("and right with it: hat up-right", press(js, 11, 1) == SDL_HAT_RIGHTUP);
  chk("the hat reads the same when asked", pockette_dpad::hat_value(js, 0) == SDL_HAT_RIGHTUP);
  chk("up released: hat right", press(js, 8, 0) == SDL_HAT_RIGHT);
  chk("right released: centred", press(js, 11, 0) == SDL_HAT_CENTERED);
  chk("down and left", press(js, 9, 1) == SDL_HAT_DOWN && press(js, 10, 1) == SDL_HAT_LEFTDOWN);
  press(js, 9, 0); press(js, 10, 0);
  chk("another button says nothing about the hat", press(js, 1, 1) == -1);
  pockette_dpad::look(0, nullptr);
  chk("a pad taken away is forgotten", press(js, 8, 1) == -1);
  SDL_JoystickClose(js); SDL_JoystickDetachVirtual(i);
  // a pad that has a real hat is left alone
  i = SDL_JoystickAttachVirtual(SDL_JOYSTICK_TYPE_UNKNOWN, 4, 17, 1);
  js = SDL_JoystickOpen(i); pockette_dpad::look(i, js);
  chk("a pad with a real hat is left alone", pockette_dpad::state.pad == -1);
  SDL_Quit();
  return fail;
}
