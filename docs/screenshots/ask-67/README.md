# ASK-67: Lighting.Technology = Voxel, before and after

Same 17 cameras in each run (client camera Scriptable, HUD hidden, ClockTime 17.5; a Godly and a Divine creature on the plaza and the first treadmill painted Quantum by the same server calls each time). Separate managed Studio, playtest, no player data shown.

- `before-*`: main (c25aded) build, no Technology in the file (Studio's migration runs).
- `after-voxel-*`: this branch, Technology = 1 (Voxel) only.
- `migration-dialog-main-build.png`: the notice Studio shows when main's build opens (not shown by the Voxel build).
- `optionB-*`: scratch build, Voxel plus the ColorGrading (Retro) and Bloom (0) children the migration adds. West wall matches main (mean difference 0.01); the Rare zone does not.

Only 6 of the 17 views (plus the 2 Option B ones) are committed here (the full set is about 41 MB). Mean absolute RGB difference per pixel, main vs Voxel only (same build twice: 1.2 to 6.2):

```
shot                           before lum after lum  meanabs  %px>30
01-plaza                         117.8   114.9    13.18   60.8%  rgbA=
02-creatures-godly-divine        104.7    95.1    15.28   71.7%  rgbA=
03-quantum-treadmill              93.9    86.1    14.48   68.8%  rgbA=
04-west-wall-grass                76.3    60.1    17.06   84.2%  rgbA=
05-north-wall-grass               92.3    76.6    17.18   84.3%  rgbA=
06-zone01-common                  87.0    74.3    14.10   73.0%  rgbA=
07-zone02-uncommon               126.4   168.8    43.81   88.4%  rgbA=
08-zone03-rare                   108.6   168.6    56.04   99.7%  rgbA=
09-zone04-epic                    74.3    99.2    36.29   80.6%  rgbA=
10-zone05-legendary              130.8   129.6     9.47   25.6%  rgbA=
11-zone06-mythic                 111.9   110.7     5.50   13.8%  rgbA=
12-zone07-godly                  101.1    92.6    10.50   45.6%  rgbA=
13-zone08-secret                  64.3    50.1    15.39   88.1%  rgbA=
14-zone09-divine                 220.7   200.5    22.21   87.4%  rgbA=
15-zone10-cosmic                  80.3    66.5    15.43   76.2%  rgbA=
16-zone11-eternal                 56.0    45.1    12.84   81.7%  rgbA=
17-zone12-transcendent            30.8    23.8     7.61   20.2%  rgbA=
```
