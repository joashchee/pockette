# pockette-standby (MIT). Buildroot passes CC and CFLAGS (with -mcpu=cortex-a35 from BR2_cortex_a35; never -march=native).
CFLAGS ?= -O2
CFLAGS += -std=gnu11 -Wall -Wextra
pockette-standby: standby.c
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ standby.c
clean:
	rm -f pockette-standby
