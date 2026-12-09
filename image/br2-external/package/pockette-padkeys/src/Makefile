# pockette-padkeys (MIT). Buildroot passes CC and CFLAGS (with -mcpu=cortex-a35 from BR2_cortex_a35; never -march=native).
CFLAGS ?= -O2
CFLAGS += -std=gnu11 -Wall -Wextra
pockette-padkeys: padkeys.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ padkeys.c
clean:
	rm -f pockette-padkeys
