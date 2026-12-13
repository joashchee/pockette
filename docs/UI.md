# Screens: text mode, and the menu

## The rule (the maintainer, 2026-12-13)

**Every R36S app and port draws a text-mode screen: 64x24 cells of ANSIapps Mono 10x20, the font's full glyph set, 256 colours, unless it is
granted graphics mode.** This includes Pockette's menu. The pad follows the shared mapping (L1 + R1 main menu, L2 + R2 context menu, L1 + R2
shows what the layout hides, Fn next panel; A accept, B back); errors stay until a key; every wait has a bar.

## Where Pockette stands

| Screen | Today | Meets the rule? |
|---|---|---|
| The menu and its tools (sound check, reports, pagers) | shell scripts on the Linux console: its own 8x16 font, 16 colours | **no** |
| NTTFiles, PlayFont | their own theme screens | yes (their projects' say) |
| LAUNCHER, the DOS prompt | mididos's picture; LAUNCHER calls its cell screen once built with ansiapps' current DOS kit | partly |
| Games and runtimes | the game's own graphics | graphics: a third-party game is not an app of ours |
| Pong (the pad test) | pixels | graphics, a test (to be granted) |

A Linux console cannot meet it: it holds 512 glyphs at most and 16 colours.

## The menu (proposed, not built)

Pockette's own LÖVE app on r3i6nos's LÖVE theme (LÖVE 11.5 and the theme are already in the image): the theme gives the cells, the font, the
colour themes, the pad mapping and the toast. The shell tools stay as they are underneath; a tool that needs the console takes the screen and
gives it back. Until each moves into the menu, the console gets ANSIapps Mono 10x20 as its font, so they are 64x24 too.

```
 Pockette                                    vol 70%   bat 82%   22:14
                                                                       
   ▶ Games            48 games on this card                            
     DOS              programs and the DOS prompt                      
     Files            NTTFiles                                         
     PlayFont         play a SoundFont                                 
     Apps             0 added from pockette/install                    
                                                                       
     Settings         sound, screen, date, cards, battery              
     Tools            checks and reports                               
     Power            sleep, restart, power off                        
                                                                       
  A open    L1+R1 menu                                                 
```

Choices for the maintainer: the items and their order; whether the checks stay in the release menu or sit behind *Tools*; Nord as the first
theme.
