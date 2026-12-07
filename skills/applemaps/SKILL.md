---
name: applemaps
description: Use the local Apple Maps CLI on macOS to find places, geocode addresses, plan routes, estimate travel times, and open Maps.
license: MIT
---

# Apple Maps

Discover capabilities with the actual executable's `applemaps --help`.
Read its advertised command-specific help and structured schemas when needed;
do not infer options from a newer source version.

- Use explicit places or coordinates. Do not infer or request current location
  without the user's direction; treat location history as sensitive.
- Prefer structured results, verify returned place identities and route legs,
  and distinguish independent ETA estimates from ordered itineraries.
- Only open Maps when requested. URL dispatch does not establish route
  availability, navigation, or a saved pin.
- Follow the executable's error and output contract. Distinguish invalid input,
  upstream failure, and no matches; do not blindly repeat failed requests.
- Use the native CLI rather than private Maps databases or GUI scripting.
