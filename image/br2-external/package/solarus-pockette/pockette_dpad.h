// pockette_dpad.h (MIT, Pockette): Solarus 1.6 reads raw joystick buttons, hats and axes and never SDL's gamepad mapping, so a quest's
// default directions ignore a D-pad that is four buttons, as the R36S's is. For a pad with no hat whose mapping names four D-pad buttons,
// this reports them as hat 0 too, as Solarus 2 does. The button events stay: a quest that reads them still gets them.
#ifndef POCKETTE_DPAD_H
#define POCKETTE_DPAD_H
#include <SDL.h>

namespace pockette_dpad {

struct State {
  SDL_JoystickID pad;   // the joystick whose D-pad is made a hat, or -1
  int button[4];        // raw button numbers: up, right, down, left
  Uint8 hat;            // the hat's value now (SDL_HAT_*)
};
static State state = { -1, { -1, -1, -1, -1 }, SDL_HAT_CENTERED };

// look at a joystick just opened at device index `index` (js may be null: forget the old one)
static inline void look(int index, SDL_Joystick* js) {
  state.pad = -1;
  state.hat = SDL_HAT_CENTERED;
  if (js == nullptr || SDL_JoystickNumHats(js) > 0) return;
  if (SDL_InitSubSystem(SDL_INIT_GAMECONTROLLER) != 0 || !SDL_IsGameController(index)) return;
  SDL_GameController* gc = SDL_GameControllerOpen(index);
  if (gc == nullptr) return;
  static const SDL_GameControllerButton want[4] = { SDL_CONTROLLER_BUTTON_DPAD_UP, SDL_CONTROLLER_BUTTON_DPAD_RIGHT,
      SDL_CONTROLLER_BUTTON_DPAD_DOWN, SDL_CONTROLLER_BUTTON_DPAD_LEFT };
  int found = 0;
  for (int i = 0; i < 4; ++i) {
    SDL_GameControllerButtonBind b = SDL_GameControllerGetBindForButton(gc, want[i]);
    state.button[i] = b.bindType == SDL_CONTROLLER_BINDTYPE_BUTTON ? b.value.button : -1;
    if (state.button[i] >= 0) ++found;
  }
  SDL_GameControllerClose(gc);   // the joystick stays open: Solarus holds it
  if (found == 4) state.pad = SDL_JoystickInstanceID(js);
}

// a joystick button event: if it is one of the D-pad's, queue the hat event that says the same
static inline void button(const SDL_Event& e) {
  if (state.pad < 0 || e.jbutton.which != state.pad) return;
  static const Uint8 bit[4] = { SDL_HAT_UP, SDL_HAT_RIGHT, SDL_HAT_DOWN, SDL_HAT_LEFT };
  for (int i = 0; i < 4; ++i) {
    if (e.jbutton.button != state.button[i]) continue;
    if (e.type == SDL_JOYBUTTONDOWN) state.hat |= bit[i];
    else state.hat &= static_cast<Uint8>(~bit[i]);
    SDL_Event h;
    SDL_zero(h);
    h.type = SDL_JOYHATMOTION;
    h.jhat.which = state.pad;
    h.jhat.hat = 0;
    h.jhat.value = state.hat;
    SDL_PushEvent(&h);
    return;
  }
}

static inline int hat_value(SDL_Joystick* js, int hat) {
  if (state.pad >= 0 && hat == 0) return state.hat;
  return SDL_JoystickGetHat(js, hat);
}

}  // namespace pockette_dpad
#endif
