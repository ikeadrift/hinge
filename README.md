# hinge

Shape four notes on arc. Play the chords around them on grid.

![Hinge moving from C major seventh through nearby chords on norns, arc 4 and grid 256](docs/hinge.gif)

[Hear the organ](https://github.com/ikeadrift/hinge/raw/refs/heads/main/docs/hinge.mp3) · [Hear the same chords on synth](https://github.com/ikeadrift/hinge/raw/refs/heads/main/docs/synth.mp3) · [Print the one-page grid guide](docs/hinge.pdf)

## Install

Connect an **arc 4** and a **grid 256** or landscape **grid 128**. Hinge uses port 1 of each device type and includes its own sound engine.

Run this in the [Maiden](https://monome.org/docs/norns/maiden/) command line.

~~~text
;install https://github.com/ikeadrift/hinge
~~~

Restart norns after installing or updating Hinge so it loads the new engine. Choose **SELECT → hinge**. For a manual install, put the whole folder at `dust/code/hinge/` with `hinge.lua` and `lib/` side by side.

## Play a first progression

Press **K3**. The starting chord is C4 · E4 · G4 · B4. Find **home** in column **8**, row **8** on a 256 or row **4** on a 128.

| Above left | Above home | Above right |
| :---: | :---: | :---: |
| Fadd9 | C major | Aadd9 |
| C7 | **Cmaj7 · home** | Cmaj7sus4 |
| Cm6 | C minor | A minor |

Tap the pad above home, then home, then the pad below it. Listen to the top note moving between B and C, and the second note moving between E and E♭. Lift your hand. The last chord stays.

Tap home again. Turn **ring 2** slowly from E toward F. Halfway there, the grid shows the chords around F. You can tap one while the ring is still moving. Repeat the same three taps to hear how one note changes the choices.

Grid taps keep all the pads in place so you can repeat a progression. Turning a ring starts a new map from the chord you're playing. Changing a pin, the root or the scale also rebuilds it.

## Sound

**Church organ** is the default. In **PARAMETERS → EDIT → sound**, switch to **synth** for the original voice. Hinge remembers your choice.

- **16 ft bass** adds a low octave. Turn it down to give close chords more space.
- **Upper pipes** brings out the higher octaves and fifths. **Brightness** changes the tone of the pipes.
- **Drift** adds slow pitch movement. **Space** sets the size and level of the hall. Hold **K2** and turn **ring 4** to change it while you play. At zero you hear the pipes dry.

Hinge synthesizes the pipes live. The attack and tone of the stops draw on [Lars Palo’s Bureå Funeral Chapel organ recordings](https://familjenpalo.se/vpo/download/).

## Read the map

- **Left and right** lower or raise the chord overall. On the home row, every note that moves goes the same way.
- **Up and down** favor bright, major colors above home and darker, minor colors below. The home column favors small changes that keep the root.
- **Diagonals** combine both. Near home, more notes tend to stay put. Farther away, each voice can move up to six semitones.
- **Bright pads** favor familiar chords in the scale. **Medium** adds color. **Dim** suggests more tension or borrowed notes. An unlit pad has no available chord.
- **Steady white** marks your selection. **Pulsing** marks home when you're away. On norns, `3 same` means three voices still play their home notes.

### Bottom row

| Columns | Gesture |
| --- | --- |
| 1–5 | Hold to shift down five to one scale steps. |
| 6 | Hold for the unshifted chord. |
| 7–11 | Hold to shift up one to five steps. |
| 12 | Gap |
| 13–16 | Tap to pin or free rings 1–4. |

Release a shift to return. Try pinning ring 1 to keep a bass note under every change. More pins leave fewer chords available.

## Arc and norns

Rings run from low to high. When two voices meet, Hinge looks for a nearby chord tone or a consonant interval. Voices can share a note. The lit marker shows pitch within the octave. The ring background gets brighter as you climb.

| Control | Action |
| --- | --- |
| K3 | Sound or mute the chord |
| E1 · E2 · E3 | Level · scale · glide |
| Hold K2 and turn rings 1–4 | Tempo · glide · scale · space |
| K2 + K3 | Save the session. Hinge also saves on exit. |

In **PARAMETERS → EDIT**, **ticks / note** changes ring sensitivity. **Ring settle** chooses a quick snap or a slide over the glide time. The grid previews the landing note in either mode. Choose **grid update → on pause** in **PARAMETERS → EDIT** to wait for a pause in ring movement. In **live** mode the last complete map stays playable while the next one is prepared.

**Grid mode** also offers **fifth voice** for a melody over the chord, **latch** for direct control of each voice, and **chords** for temporary changes on the bottom two rows. Choose **chord map** to return.
