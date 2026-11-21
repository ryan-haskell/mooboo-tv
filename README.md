# @ryan-haskell/mooboo-tv
> My home app for browsing my DVD and BluRay collection

## Overview

This project is two apps in one:
1. A normal web app served at `https://mooboo.tv` for use on mobile, tablet, desktop devices
2. A TizenOS app for my Samsung TV, so I can easily watch movies or shows without needing to use AirPlay/Chromecast

For this reason, there are two entrypoints:

1. `index.html` – Used by TizenOS as the entry point
2. `vite.html` – Used for local development, the webapp build

Internally, they are powered by the same Elm program, mounted with different startup JSON flags. This allows me to maintain one codebase, but still be able to tell if I am on a TV or in a web browser.