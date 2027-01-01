# Installing a Pockette pre-release (one page)

For anyone who downloads a card image from this repository's Releases page. The Pockette Installer is not released yet, so for now you write the card with an
ordinary card-writing program. **This is a pre-release: expect rough edges, and use a spare card.**

## Is it for your console?

- **Genuine R36S only** (Rockchip RK3326). Do not use it on a look-alike or clone (RK3326S, PX30S, "R36S clone"): the wrong software has over-driven the speaker on some.
- **One screen type only, "Panel 4".** On any other the screen stays dark. If you have your original card, its files may name the panel in use. There is no other sure way to tell yet.
- It has run on two consoles, both with Panel 4: one with 1 GB of memory, one with 2 GB and built-in Wi-Fi. Pockette does not use the Wi-Fi.

## You need

- A **spare microSD card. Everything on it is erased.** Take 16 GB or more; the smallest that works is not known. Keep your original card as it is: putting it back brings your old system back.
- A computer with a card reader, and a card-writing program that takes `.img.xz` files, such as Raspberry Pi Imager or balenaEtcher. We have not tried every program or system.

## Check the download

Download the card image (`pockette-...-pocketteloader.img.xz`), `SHA256SUMS` and `SHA256SUMS.minisig` into one folder. With [minisign](https://jedisct1.github.io/minisign/):

```
minisign -V -P RWRG8eWh22vFfpBZV9+BKTX+CofRl412FE0I6Jd0rm4DpN8Jx13Rlrb7 -m SHA256SUMS
shasum -a 256 pockette-*.img.xz
```

The first must say the signature is verified. The second must print the same code as the image's line in `SHA256SUMS` (Linux: `sha256sum`; Windows: `certutil -hashfile FILE SHA256`).
If either does not match, do not use the file.

## Write the card

1. Choose the image as it is; no need to unpack it.
2. Choose the card, and **look at its name and size twice**: whatever you choose is erased.
3. Turn down any offer to customise the system (name, Wi-Fi, SSH). Let the program check what it wrote.
4. If the computer then says a drive cannot be read, **do not format it**: one part of the card is only for the console.

## The first start

1. Charge the console. With it off, put the card in the slot your original card was in, and turn it on.
2. It says **FIRST START** and shows its steps: it checks the console, then makes room for your files, with a soft ping every few seconds. Leave the card in.
3. **It turns itself off in the middle; that is right.** Turn it on again with the power button. It makes its own space on the card, then the menu opens.
4. If it asks whether you can see the screen, press A, B, X or Y.

If the screen is dark but you hear pings, your panel is not Panel 4. Wait 3 minutes, hold the power button until it is off, and put your original card back.

Your files go on the drive called **EASYROMS**: music, SoundFonts, DOS programs in `DOS`, apps in `pockette/install`. A second card in the other slot works too (`DATA-CARD.md`).

## What to know

- A short press of the power button is sleep; *Power off* in the menu turns the console off (holding the button 2 seconds should too; not tried yet). It sleeps by itself after 10 minutes unused, but not in DOS.
- **USB headphones in the USB-C port are not reliable yet.** Sometimes they are not found at the start, or are lost after sleep, mostly on consoles with built-in Wi-Fi. Unplug them and plug them in again, or
  choose *Tools > USB devices*, which searches for them; it does not always help. **The speaker and the headphone jack are not affected.**
- There is no update from the console yet: a newer Pockette means writing the card again. Copy your files off first.
- What has not been tried or measured is in the README ("Performance" and "What has run, and what has not").

## Tell us how it went

Open an issue on this repository titled `Unit report: <board label>` (the text on the board or the back of the console). Say what you saw and heard, and attach the folder
`pockette-units` from the card's **BOOT** drive, zipped. What it holds, and what it does not, is at the end of `TESTERS.md`.
