## [Austin] Dec 9, 2026 — Shop boss banner fits long boss texts (#296)

The shop's "Boss this ante" banner no longer runs under the shop cards when the boss text is long (Drought wrapped to a fourth line and was cut off). `Shop._refresh_boss_preview` now shrinks the banner font (14, 13, 12, 11) with `_fit_desc` until the whole text fits.
