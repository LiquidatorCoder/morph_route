# morph_route example

A small made-up wallet. All data is local; nothing is sent anywhere.

| Where | Widget | What it shows |
|---|---|---|
| **Send** | `MorphTile` | the signature look: fade, backdrop blur, accent scrim, 3D tilt, press tint and haptic |
| Send, a recipient | `MorphTile` inside a morph route | a nested morph; Send has its own `MorphRecede` |
| **Receive** | `MorphTile` | `ContainerTransitionType.fadeThrough` from a coloured tile |
| **Swap** | `OpenContainer` | used directly; **Confirm swap** closes with `returnValue`, delivered to `onClosed` |
| **Borrow** | `MorphTile` | a regular `MaterialPageRoute` pushed on top of the morph route, then popped |
| Activity rows | `MorphSource` + `MorphPage` | go_router at `/activity/:id`; the Mara Lind row uses `MorphSwipeBack.slide` |
| Tune button (top right) | all of the above | open duration, blur, tilt, peak corner radius, recede scale and slow motion |

The home screen is wrapped in `MorphRecede`, so it scales back while a route is open. It follows
the system light or dark theme.

```bash
flutter run
```

## End-to-end tests

`integration_test/morph_e2e_test.dart` drives the app on a real device or simulator: open and close
latency and frame timings, return values, push-on-top, double tap, close mid-open, rotate-while-open
landing, the edge swipe (iOS only), a nested morph, a go_router activity row, the tuning panel, the
largest accessibility text size and Reduce Motion. The timing scenarios print a `PERF {json}` line.

```bash
flutter test integration_test -d <device-id>
```
