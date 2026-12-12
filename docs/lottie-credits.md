# LottieFiles motion credits

All seven JSON assets are local vector animations, free on LottieFiles under the [Lottie Simple License (FL 9.13.21)](https://lottiefiles.com/page/license/). The bundled [license text](../assets/lottie/LICENSE.txt) applies to all original and adapted animations, including the preview clips embedding them.

| State | Source | Creator | Adaptation |
| --- | --- | --- | --- |
| `thinking` | [Pulse Typing Dots](https://lottiefiles.com/free-animation/pulse-typing-dots-F9dUQ7kMno) | pulsemotion | Tinted clay; sized for inline text |
| `recording` | [AudioBars](https://lottiefiles.com/free-animation/audiobars-VcchmXFVvA) | Mansi Prajapapti | Tinted cream in the voice control |
| `sent` | [Paper Plane Icon Animation](https://lottiefiles.com/free-animation/paper-plane-icon-animation-QQD4tZfrte) | Shubham Bhamare | Tinted clay, shortened to a departure beat, mirrored in Arabic |
| `success` | [Checkmark](https://lottiefiles.com/free-animation/looply-03-checkmark-minimal-uMfGgQPq1F) | Looply | White backing removed; playback shortened and tinted |
| `failed` | [Outlined Failed](https://lottiefiles.com/free-animation/outlined-failed-m3LApfFnYE) | Xiaoshan He | Tinted clay and trimmed after the mark resolves |
| `empty_chat` | [No Message - Empty State](https://lottiefiles.com/free-animation/no-message-empty-state-q8ERDeg7A8) | Ram Bharathi | Tinted clay and played once |
| `empty_search` | [No Result](https://lottiefiles.com/free-animation/no-result-N6OLXDW3N7) | Michiel Belmonte | Tinted clay and trimmed to the initial search motion |

## Re-recording previews

Run `flutter test test/screens_test.dart --name 'Lottie ' --dart-define=RECORD_LUMEN_MOTION=true` to capture 20 fps PNG frames from the production Arabic widgets into `/tmp/lumen-motion/`. The microphone and reply states use local test inputs. The save preview actually writes to the test workspace. These captures aren't a test of device microphone or network access.
