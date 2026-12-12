## Design system

The UI is governed by [`docs/premium-flutter-design-system.md`](docs/premium-flutter-design-system.md).
It is not inspiration: it is the rule book. Tokens (`lib/core/tokens.dart`) and the
component kit (`lib/core/kit.dart`) are copied from it, and screens are built from
those widgets (`AppCard`, `SettingsGroup`, `SettingsTile`, `PillButton`, `AppChip`,
`FloatingNavPill`, `KitComposer`, `StepTrace`, `EmptyState`, `Skeleton`, `Greeting`).
Do not restyle the kit, do not hardcode colours, radii or font sizes in a screen.

Palette: the **midnight** mood for dark and **mist** for light (never pure black or
white), seeded from the **Frost Gray** accent (`#2B2F36`), lifted to a silver on dark
so the primary action keeps its contrast. Display type is Newsreader (Latin) with
Amiri (Arabic); body is SF Pro Display with Rubik.

# Lumen

A personal AI chat app for Android: Flutter, iOS 27 liquid glass interface, streaming replies,
per-chat system prompts, image attachments, a workspace for saved snippets, and a settings area
built from separate sub-pages.

Personal use only. Not published, not distributed.

## Build

GitHub Actions builds a release APK on every push to `main` (see `.github/workflows/android.yml`)
and publishes it as the `apk-latest` release asset.

Locally:

```
flutter pub get
flutter build apk --release
```

## AI providers

- Free.ai - keyless, SSE streaming, model `qwen7b` (served by Qwen3-30B-A3B-Instruct).
  Unofficial: the endpoint expects to look like free.ai's own web front end, so it can change or
  stop working at any time and is not sanctioned for shipped products.
- Any OpenAI-compatible endpoint: set the base URL, API key and model in Settings -> Models.

## Signing

The release keystore lives at `android/app/lumen-release.jks` with `android/key.properties`, in this
private repository only, so later builds install over earlier ones. If this repository is ever made
public, rotate the key first.

## Fonts and licences

- Rubik (SIL Open Font License) - UI text, Latin and Arabic.
- JetBrains Mono (SIL Open Font License) - code.
- Icons: Material rounded icon set (Apache 2.0) and cupertino_icons (MIT).
- Apple SF Pro / SF Arabic and AppleColorEmoji are not bundled: Apple's licence does not allow
  shipping them inside an Android app. Emoji render through the Android system emoji font.

## Screenshots

`test/screens_test.dart` renders every page off-device at 720x1560 through Flutter's own
renderer and writes PNGs to `test/goldens/`. Run:

```
flutter test test/screens_test.dart --update-goldens
```

Two things that will waste an hour if forgotten:
- Real file IO inside a widget test only completes inside `tester.runAsync(...)`. Without it the
  test hangs before the first frame, which looks like a rendering problem and is not one.
- The Material icon font must be loaded explicitly with a `FontLoader('MaterialIcons')` pointing at
  the SDK's `MaterialIcons-Regular.otf`, otherwise every icon renders as an empty box.
