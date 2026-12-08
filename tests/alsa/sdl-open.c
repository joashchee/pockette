/* Opens the default sound device the way the runtimes do (SDL2, ALSA, 44.1 kHz stereo S16, 1024 samples), plays 0.3 s of silence, closes. */
#include <SDL2/SDL.h>
#include <stdio.h>
int main(void)
{
  if (SDL_Init(SDL_INIT_AUDIO)) { printf("SDL init: %s\n", SDL_GetError()); return 1; }
  SDL_AudioSpec want = {0}, have; want.freq = 44100; want.format = AUDIO_S16SYS; want.channels = 2; want.samples = 1024;
  SDL_AudioDeviceID d = SDL_OpenAudioDevice(NULL, 0, &want, &have, SDL_AUDIO_ALLOW_ANY_CHANGE);
  if (!d) { printf("SDL open: %s\n", SDL_GetError()); return 1; }
  printf("SDL opened %d Hz %d ch %d samples\n", have.freq, have.channels, have.samples);
  SDL_PauseAudioDevice(d, 0); SDL_Delay(300); SDL_CloseAudioDevice(d); SDL_Quit(); return 0;
}
