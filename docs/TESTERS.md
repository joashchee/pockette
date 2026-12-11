# Testing Pockette on your R36S (one page)

Thank you for trying a Pockette test card. It runs a few checks, writes what it finds to the card, and lets us learn how R36S
models differ. **It is a test build:** it may not show a picture on your screen, and it changes nothing on your console itself (only
the card is written). Put your own card back afterwards and your console is as it was.

## Before you start

- **Genuine R36S only** (Rockchip RK3326 inside). Some look-alike clones use other parts, and on some of them the wrong software has
  over-driven the speaker. If the seller's page or the original card says RK3326S, PX30S, R36S "clone", or the board says something other
  than R36S, please do not use this card. The card also checks for itself: if it doubts the board, it refuses the loud sound tests.
- Charge the console. Have a computer that can read a microSD card, and if you have them, 3.5 mm stereo earphones with a **3-contact
  (TRS)** plug (not a headset plug with a microphone ring).
- Write down the **board label**: the text printed on the back of the console or on the board under the back cover (for example
  `R36S-V20 2023-12-23`). If you have the original card, its folder names `Panel 0` to `Panel 5` and which one is in use help too.

## On the console

1. Take out your own card and put the test card in **the slot your own card was in** (the one the console starts from), then switch on.
2. Wait about 10 seconds. You may see text and then a menu, or the screen may stay dark: **both are useful results.** A dark screen
   means your panel differs from ours; the card still runs its checks and plays soft tones.
3. If you see the menu, note the **unit code** at the top left (it starts with `u-`, for example `u-a1a10604`). It is how your results
   are kept apart from other consoles' on the same card. It is made from your chip's ID but is not the ID itself.
4. If you see the menu: choose **Sound check** and answer its questions, then **Full report (2 min)** and leave the console alone
   until it says done (you should hear a soft ping every few seconds, then a short rising tone). Then **Power off**.
5. If the screen stayed dark: wait 3 minutes, then hold the power button to switch off.

## On the computer

1. Put the test card in the computer. Open the drive called **BOOT**, then the folder **pockette-units**. There is one folder per
   console that used this card; yours is the newest one (its name is your unit code).
2. In your folder, open **notes.txt** in a text editor, answer the questions in it (the board label first), and save it.
3. Send the whole **pockette-units** folder back, zipped: attach it to a new issue on the Pockette repository on GitHub, titled
   `Unit report: <your board label>`, or send it to whoever gave you the card.

## What the folder holds, and what it does not

- `unit.txt` and `index.tsv`: your unit code, how many times the card started on it, memory size, the chip's grading values, a code
  for the card, the board label you typed, and a model fingerprint (a code that should be equal on two consoles of the same model).
- `first-boot.txt`: how the first start went (each step's time, error lines) and the device report.
- `report-boot*.txt`, `sound-check-*.txt`, and others: what the checks measured (speed, battery, temperature, sound settings, which
  buttons exist, the screen's own ID).
- `dmesg-boot*.txt`: the system's start-up log. If a USB network adapter was plugged in, it may name that adapter's hardware address;
  delete that file before sending if you prefer.
- **Not in it:** your chip's raw serial number, Wi-Fi names or passwords, games, or anything from your own card.

## For whoever prepares the card

Put an empty file **`report-on-boot`** on the card's BOOT drive, so the full report runs by itself at every start (with its soft ping
and done tone): that is what brings results back from a console whose screen stays dark. Leave out `ssh-on`. Give each tester this page.
