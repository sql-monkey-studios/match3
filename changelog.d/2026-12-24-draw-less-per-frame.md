## [Tommy] Dec 24, 2026 — Candies and the night sky do less work per frame (#471)

- A candy is drawn once for each state it is in. Its moving parts (halos, sparkles, turning wedges and swirl, shiny glint, charge bolt, selection pulse) are child canvas items that only turn, scale, fade or hide. A bomb stands still until its timer is 2.
- Plain candies, the still parts of specials and the night's stars are stored as triangle lists (`CandyArt.Shape`).
- Web build on an Intel UHD 630 Mac, frame time: full board of mixed specials 50 to 7 ms by day, 52 to 7.4 ms at night; plain board 9.8 to 2.7 ms; night sky 5.8 to 2.8 ms. Day sky unchanged.
