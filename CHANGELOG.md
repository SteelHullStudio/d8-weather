# Changelog

## 0.1.19 (30 December 2026)

Needs Day8Core 0.7.263 or newer.

- **Steps in the snow sound soft.** Twenty recordings of real steps take the place of the four old sounds: a light crunch in thin
  snow, a dull one in deep snow. Never the same one twice in a row, softer when you walk or sneak, and somebody who runs is not
  heard at every single footfall. Who recorded them: [CREDITS.md](CREDITS.md).
- `Winter.StepVolume` is about half as loud as before at the same number. `0` leaves only the game's own steps.
- **Footprints:** two new settings under `SnowCover`, for how long a print stays (`FootprintMinutes`) and how many each player's game
  keeps (`FootprintMax`). `Footprints = false` turns them off.
- **The glints on the snow are off.** From close by they were little grey and white squares. `Glints` takes the place of `Sparkle`
  under `SnowCover`: set it higher than `0` if you want them anyway.
