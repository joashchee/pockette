# pockette-pong (MIT). Buildroot passes CC and CFLAGS (with -mcpu=cortex-a35 from BR2_cortex_a35; never -march=native).
CFLAGS ?= -O2
CFLAGS += -std=c11 -Wall -Wextra
pockette-pong: pong.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ pong.c -lm
clean:
	rm -f pockette-pong
