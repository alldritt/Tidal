# Tidal

A tide chart for [PlayDate](https://play.date) gaming system. The crank scrolls through time, the centre line is the
moment you are looking at, and a callout appears on each high tide, low tide,
sunrise, sunset, first light, last light and moon phase. A small moon marks each night.

<img src="docs/screenshot.png" width="400" alt="Tidal showing a high tide of 4.60 m at Vancouver, with the tide curve, night shading and the callout panel">

| Control | Action |
| --- | --- |
| Crank | Scroll through time (one slow turn is 6 hours; spin faster to go further) |
| Left / Right | Previous / next event |
| Up / Down | Back / forward one day |
| A | Return to now |
| B | Choose a station |
| System menu | Metres or feet, click sounds, About |

## Build

    pdc source Tidal.pdx
    open Tidal.pdx

## How it works

Tides are computed on the device from harmonic constants, so no network is needed.
The constants are fitted to official predictions from the Canadian Hydrographic
Service and NOAA. Heights are relative to chart datum (Canada) or MLLW (US).

To add a station, add a line to `tools/stations.json` (keep one object per line), then:

    python3 tools/fetch.py    # downloads predictions, about a minute per Canadian station
    lua tools/fit.lua         # writes source/stations.lua and reports the fit error
    lua tests/test.lua        # compares highs and lows with the official tables

`fetch.py` also writes `source/zones.lua` from the system time zone database. Rerun it
if daylight saving rules change.

Predictions are astronomical tides only. They leave out weather effects. Not for navigation.

## License

The code is available under the [MIT License](LICENSE). That license does not cover:

- the Canadian station data in `source/stations.lua`, which is under the terms below and
  may not be used commercially
- the fonts in `source/fonts`, which are under CC BY 4.0

## Canadian tide data

The Canadian stations are derived from Canadian Hydrographic Service data under its
[licence agreement](https://tides.gc.ca/en/licence-agreement), which does not allow
commercial use. It requires this notice:

> This product is not to be used for navigation.
>
> This product was made by or for the User Late Night Software and contains intellectual
> property (Data) of the Canadian Hydrographic Service of the Department of Fisheries and
> Oceans. The copyrights in the Data are and remain the property of His Majesty the King in
> Right of Canada and shall not be sold, licensed, leased, assigned or given to a third party.
> The incorporation of the Data in this product does not constitute an endorsement or an
> approval of this product by the Canadian Hydrographic Service, the Department of Fisheries
> and Oceans or His Majesty the King in Right of Canada.

## Credits

The Roobert fonts in `source/fonts` come from the PlayDate SDK by Panic, licensed under
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
