// r3i6nos: the R36S pad as a DOS keyboard and mouse (GPL-2.0-or-later); on only with R3I6NOS_PAD set
#pragma once
union SDL_Event;
struct SDL_Renderer;
bool r3_pad_event(const SDL_Event& event); // true when the event was the pad's and is used up
void r3_pad_tick();                         // each look for host events: sticks, taps, the way out
void r3_osk_draw(SDL_Renderer* renderer); // the on-screen keyboard over the picture, when it shows (called just before a frame is presented)
void r3_repaint();                           // present the last picture again with the keyboard as it is now (defined in sdlmain.cpp)
void r3_pad_program_start(const char* path); // DOS_Execute: a program starts; its executable's host path (or DOS path), so its own keymap is read
void r3_pad_program_end();                   // DOS_Terminate: the program in front ends; the one that started it, or the prompt, is in front again
