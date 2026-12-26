# SnapJolt artwork

The three mascot PNGs were generated with the built-in OpenAI ImageGen tool. No command-line generator was used. They are the source assets for the game library, avatars, game screens, score cards and store banner. To keep this project portable, all paths below are relative to the project. The reusable prompt set below reconstructs the original creative brief. The prior generation session’s exact prompt strings were unavailable on resume.

| Character | Final project asset | Role |
| --- | --- | --- |
| Blitz | [assets/mascots/duel.png](../assets/mascots/duel.png) | Red sparring partner in Jolt Duel |
| Pip | [assets/mascots/echo.png](../assets/mascots/echo.png) | Purple memory coach in Echo Pop |
| Pico | [assets/mascots/bingo.png](../assets/mascots/bingo.png) | Yellow photographer in Snap Bingo |

## Prompt set for future variations

**Shared direction**

Create a single original premium 3D toy mascot for a colorful mobile camera arcade. Show the whole character in a readable action pose, with an expressive face, big glossy dark eyes, sculpted details, rounded proportions, soft studio lighting and carefully textured vinyl or rubber. Use rich saturated colors that stay legible at small sizes. Make a square transparent PNG. Leave a narrow clear margin around the silhouette. Exclude scenery, background, lettering, logos, brand marks, floor and UI.

**Blitz**

A fiery scarlet spark-shaped boxer with a lightning tuft, angled brows, a cheeky open grin, a yellow and white striped tied sport headband, red boxing gloves and cream sneakers with red accents. One glove punches towards the viewer with playful foreshortening. The feet and full lightning silhouette are visible. Keep the expression spirited and friendly.

**Pip**

Use Blitz as the reference for the toy finish, lighting, face language and scale. Design a distinct vivid purple, short-tentacled octopus-like creature in midair, winking with joy. Give Pip bright mint-green over-ear headphones with small yellow star details, two purple stalks and rounded colorful memory tokens with a star, a heart and a circle. Keep the pose buoyant and the silhouette easy to understand.

**Pico**

Use Blitz as the reference for the toy finish, lighting, face language and scale. Create a distinct golden-yellow chick with a teal visor, orange beak and feet, little feather tufts and a delighted face. Pico holds a chunky cream toy camera with a large reflective blue-purple lens pointed towards the viewer. Show an energetic stepping pose with both wings and feet.

## Other graphics and audio

The app mark uses a lime lightning bolt framed by a white focus reticle. The Android vector resources are in `android/app/src/main/res`. The web icon is `web/bolt.svg`. The Flutter rendering components are in `lib/ui/design.dart`. The short nonmusical effects are generated locally with `python tool/effects.py`. See [third-party notices](../THIRD_PARTY.md) for the licensed typefaces, pictograms and SDKs.

## Recreate the exports

```powershell
flutter test --no-pub --dart-define=STORE=true tool/render_test.dart
```

This renders the widgets with fictitious test profiles into `docs/screens`, the three-screen [overview](showcase.png) and the [store artwork](store/). The dense export uses 450 × 800 logical pixels at a 2.4 scale for portrait screenshots. The test-only fixture camera image is excluded from store exports. Normal app sessions load account data through Firebase and the API.
