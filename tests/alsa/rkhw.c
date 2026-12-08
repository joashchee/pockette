/* A stand-in for the R36S sound card (RK3326 I2S1 + RK817 codec) as an alsa-lib external plugin, for tests/test_alsa_default.sh.
 * Its limits are the card's, read from the kernel sources (6.12): Rockchip's dmaengine PCM (period 32 to 8192 bytes, 1 to 52 periods,
 * buffer at most 64 KiB), the I2S and codec DAIs (2 to 8 channels, S16/S24/S32, the standard rates 8 to 96 kHz), MMAP and RW interleaved.
 * Everything written is played at once (the pointer follows the application), so aplay ends. Not the kernel's own refinement: a stand-in. */
#include <alsa/asoundlib.h>
#include <alsa/pcm_external.h>
typedef struct { snd_pcm_ioplug_t io; } rk_t;
static int rk_start(snd_pcm_ioplug_t *io) { (void)io; return 0; }
static int rk_stop(snd_pcm_ioplug_t *io) { (void)io; return 0; }
static snd_pcm_sframes_t rk_pointer(snd_pcm_ioplug_t *io) { return io->appl_ptr % io->buffer_size; }
static snd_pcm_sframes_t rk_transfer(snd_pcm_ioplug_t *io, const snd_pcm_channel_area_t *a, snd_pcm_uframes_t o, snd_pcm_uframes_t s)
{ (void)io; (void)a; (void)o; return s; }
static int rk_close(snd_pcm_ioplug_t *io) { free(io->private_data); return 0; }
static int rk_hw_params(snd_pcm_ioplug_t *io, snd_pcm_hw_params_t *p)
{ (void)p; fprintf(stderr, "rkhw: hw_params ch %u rate %u fmt %s period %lu buffer %lu\n", io->channels, io->rate,
    snd_pcm_format_name(io->format), (unsigned long)io->period_size, (unsigned long)io->buffer_size); return 0; }
static const snd_pcm_ioplug_callback_t cb = { .start = rk_start, .stop = rk_stop, .pointer = rk_pointer, .transfer = rk_transfer,
  .close = rk_close, .hw_params = rk_hw_params };
SND_PCM_PLUGIN_DEFINE_FUNC(rkhw)
{
  (void)root; (void)conf;
  rk_t *r = calloc(1, sizeof *r); int err;
  if (!r) return -ENOMEM;
  r->io.version = SND_PCM_IOPLUG_VERSION; r->io.name = "rkhw"; r->io.callback = &cb; r->io.private_data = r; r->io.mmap_rw = 1;
  if ((err = snd_pcm_ioplug_create(&r->io, name, stream, mode)) < 0) { free(r); return err; }
  static const unsigned acc[] = { SND_PCM_ACCESS_MMAP_INTERLEAVED, SND_PCM_ACCESS_RW_INTERLEAVED };
  static const unsigned fmt[] = { SND_PCM_FORMAT_S16_LE, SND_PCM_FORMAT_S24_LE, SND_PCM_FORMAT_S32_LE };
  static const unsigned rates[] = { 8000, 11025, 16000, 22050, 32000, 44100, 48000, 64000, 88200, 96000 };
  snd_pcm_ioplug_set_param_list(&r->io, SND_PCM_IOPLUG_HW_ACCESS, 2, acc);
  snd_pcm_ioplug_set_param_list(&r->io, SND_PCM_IOPLUG_HW_FORMAT, 3, fmt);
  snd_pcm_ioplug_set_param_minmax(&r->io, SND_PCM_IOPLUG_HW_CHANNELS, 2, 8);
  snd_pcm_ioplug_set_param_list(&r->io, SND_PCM_IOPLUG_HW_RATE, 10, rates);
  snd_pcm_ioplug_set_param_minmax(&r->io, SND_PCM_IOPLUG_HW_PERIOD_BYTES, 32, 8192);
  snd_pcm_ioplug_set_param_minmax(&r->io, SND_PCM_IOPLUG_HW_PERIODS, 1, 52);
  snd_pcm_ioplug_set_param_minmax(&r->io, SND_PCM_IOPLUG_HW_BUFFER_BYTES, 64, 65536);
  *pcmp = r->io.pcm; return 0;
}
SND_PCM_PLUGIN_SYMBOL(rkhw);
