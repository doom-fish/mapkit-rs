# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- Require doom-fish-utils 0.5.

## [0.4.3] - 2026-12-02

### Fixed

- A binary in another package that uses this crate now starts on Apple silicon with the default deployment target. Before, it stopped at launch with `Library not loaded: @rpath/libswift_Concurrency.dylib`, because the rpaths of the build script apply only to the targets of this package. The Swift bridge now calls the completion-handler forms of the `MKLocalSearch`, `MKDirections`, `MKMapSnapshotter`, `MKGeocodingRequest`, and `MKReverseGeocodingRequest` operations directly. It no longer uses the Swift concurrency library ([doom-fish/screencapturekit-rs#171](https://github.com/doom-fish/screencapturekit-rs/issues/171)).
- The build script no longer adds the `usr/lib/swift/macosx` directory of the Xcode toolchain as an rpath. That directory does not contain the Swift runtime libraries ([doom-fish/screencapturekit-rs#171](https://github.com/doom-fish/screencapturekit-rs/issues/171)).
- The README tells how to build an `x86_64` binary for macOS 13.0. With the default `x86_64` target, macOS 10.12, the binary loads the Swift runtime through `@rpath` and stops at launch ([doom-fish/screencapturekit-rs#171](https://github.com/doom-fish/screencapturekit-rs/issues/171)).

## [0.4.2] - 2026-10-26

### Fixed

- Update the test assertions for Clippy 1.99 on hosted runners.

## [0.4.1] - 2026-10-26

### Fixed

- Build the Swift bridge with the default SwiftPM build engine and use its reported product directory.

## [0.4.0] - 2026-09-24

### Added

- `MKMapView::set_delegate` connects an `MKMapViewDelegate` through a Swift
  proxy and returns an `MKMapViewDelegateRegistration`; dropping it removes
  the delegate. The delegate lives in a `doom-fish-utils` `CallbackContext`
  that the proxy keeps alive until MapKit can no longer call it. Region,
  loading, rendering, selection, drag, user-location and tracking-mode
  callbacks arrive, and `map_view_renderer_for_overlay` supplies the renderers
  that make overlays draw. Re-entrant callbacks are skipped and panics are
  contained.
- `MKAnyOverlay`, one variant per overlay type, passed to
  `map_view_renderer_for_overlay`.
- `MKOverlayRendering`, implemented by every renderer type.
- `tests/main_thread.rs`, a harness-free test binary that runs the view round
  trips, the map view delegate and the search completer on the process main
  thread.
- Style setters and getters on every path renderer (`MKOverlayPathRenderer`,
  `MKCircleRenderer`, `MKPolylineRenderer`, `MKGradientPolylineRenderer`,
  `MKPolygonRenderer`, `MKMultiPolylineRenderer` and `MKMultiPolygonRenderer`):
  stroke color, line width, line cap, line join, miter limit, dash phase and
  pattern, rasterization, content scale factor and `set_alpha`, plus fill color
  on the circle, polygon, multi-polygon and generic path renderers. Colors are
  the new sRGB `MKColor`; caps and joins are `MKLineCap` and `MKLineJoin`.
- `MKGradientPolylineRenderer::set_colors`, `colors` and `locations`.
- `MKTileOverlayRenderer::set_alpha`.
- `MKLocalSearchCompleter::set_delegate` connects an
  `MKLocalSearchCompleterDelegate` through a Swift proxy and returns an
  `MKLocalSearchCompleterDelegateRegistration`; dropping it removes the
  delegate. MapKit calls it on the main thread with each new set of results or
  the error. As with the map view delegate, the delegate lives in a
  `CallbackContext` that the proxy keeps alive until MapKit can no longer call
  it, re-entrant callbacks are skipped and panics are contained.
- `MapKitError::MainThreadRequired`, returned by main-thread-only objects used
  on another thread.

### Fixed

- A dropped `SnapshotterStartFuture` leaked the snapshot it had received or
  received later.
- The synchronous `MKMapSnapshotter::start` read its result without a lock
  after a timeout, while a late completion could still write it, and never
  cancelled. The result is now lock-protected and a timeout cancels the
  snapshot.
- On the main thread, synchronous search, directions, geocoding, Look Around
  and map-item calls spun the run loop, re-entering the app's event handling
  mid-call. They now return an error there. Off the main thread their
  result is lock-protected, and a timeout cancels the request.
- Creating an `MKGeocodingRequest` or `MKReverseGeocodingRequest` before macOS
  26 ran macOS 26 code. It now returns an error.
- `COVERAGE.md` and the audits no longer present the Rust-only control and
  view-controller models or the unconnected `MKMapViewDelegate` as bridged
  AppKit objects. The README states the macOS 13 minimum and the thread rules.
- Every overlay renderer call hopped to the main queue with
  `DispatchQueue.main.sync`, which deadlocked whenever the main thread was
  blocked, for example under the default test harness. MapKit's renderers are
  not main-thread bound, so the bridge now calls them on the caller's thread.
- `MKLocalSearchCompleter`'s state and option calls hopped to the main queue
  with `DispatchQueue.main.sync` and no timeout, so they hung whenever the main
  thread was blocked, and its `refresh*` methods waited for the main queue.
  MapKit delivers completer results on the main thread and only starts a search
  from the run loop of the thread that set the query, so the completer is now
  main-thread only: its calls run inline there, results reach a real delegate,
  and nothing in the bridge waits on the main queue without a deadline.
- A plain `cargo test` reached Apple's servers: the snapshot tests downloaded
  map tiles, the async future tests started a snapshot and queued search,
  directions and geocoding requests, and the main-thread checks loaded maps,
  started location services and searched with the completer. Those tests now
  run only when `MAPKIT_LIVE_TESTS=1` is set, so a plain `cargo test` makes no
  network requests. The awaited local search moved to `tests/main_thread.rs`,
  where the main run loop can deliver it.

### Changed

- **Breaking:** `MKAnnotation` and `MKOverlay` are sealed, as is the new
  `MKOverlayRendering`. The bridge hands the pointer they return to MapKit, so
  an implementation outside the crate could make MapKit use an arbitrary
  pointer.
- **Breaking:** renderer setters return `MapKitError::InvalidArgument` for a
  line width, miter limit, dash phase or dash length that is negative or not
  finite, for an all-zero dash pattern, and for an alpha, stroke start, stroke
  end, gradient location or color component outside 0 to 1. `set_alpha`,
  `set_line_width`, `set_line_dash_phase`, `set_line_dash_pattern`,
  `set_stroke_start` and `set_stroke_end` passed such values to MapKit before.
- **Breaking:** `MKMapView`, the annotation views and `MKUserTrackingButton`
  return `MapKitError::MainThreadRequired` when used off the main thread
  instead of hopping to the main queue with `DispatchQueue.main.sync`, which
  deadlocked when the main thread was waiting.
- **Breaking:** `MKLocalSearchCompleter::new` and the completer's calls return
  `MapKitError::MainThreadRequired` off the main thread instead of hopping to
  the main queue with `DispatchQueue.main.sync`. `MKLocalSearchCompleterDelegate`
  requires `Send + 'static`.
- **Breaking:** synchronous search, directions, geocoding, Look Around and
  map-item calls return an error on the main thread.
- **Breaking:** `MKMapViewDelegate` now requires `Send + 'static`.
  `map_view_renderer_for_overlay` takes an `&MKAnyOverlay` and returns
  `Option<Box<dyn MKOverlayRendering>>`.
- **Breaking:** the minimum supported Rust version is now 1.82 (was 1.76).
- `doom-fish-utils` requirement is now `>=0.4.1, <0.5`.

### Removed

- **Breaking:** the `MKMapViewDelegate` methods the bridge does not deliver:
  `map_view_view_for_annotation`, `map_view_did_add_annotation_views`,
  `map_view_selection_accessory_for_annotation`,
  `map_view_did_add_overlay_renderers` and
  `map_view_cluster_annotation_for_member_annotations`.
- The empty `MapKitBridge.h` header and its `publicHeadersPath`.
- **Breaking:** `MKLocalSearchCompleter::refresh`, `refresh_with_timeout` and
  `refresh_with_delegate`. They blocked until MapKit delivered on the main
  queue, which cannot happen on the main thread the completer needs; use
  `set_delegate`.

## [0.3.9] - 2026-05-20

- Migrated local `take_string` body to call `doom_fish_utils::ffi_string::take_owned_cstring_c`. Centralises the duplicated FFI take-string pattern fleet-wide. No public API change.

## [0.3.8] - 2026-05-20

- Added in-`src/` unit tests across `geometry.rs`, `error.rs`, and `selection_accessory.rs` (Tier 2 quality polish), providing fast `cargo test --lib` fail-fast signal alongside the existing integration tests under `tests/`.

## [0.3.7] - 2026-05-20

- Clippy hygiene sweep: cleared all `-D warnings` lints across the crate. No public API change.

## [0.3.6] - 2026-05-20

- Widen `doom-fish-utils` dependency bound to `<0.4` so the 0.3.x SPSC-ring release resolves cleanly. No source changes.

## [0.3.5] - 2026-05-19

- Bump MSRV from 1.70 to 1.76 to match fleet baseline.

## [0.3.4] - 2026-05-18

### Changed

- Added `///` docs across the public Rust surface in `src/` (excluding the FFI layer), referencing the corresponding MapKit framework APIs and raising rustdoc coverage to 88.8%.
- Documented the root module exports, public wrapper types, associated constants, fields, constructors, getters, setters, and re-export helper modules used by the crate.

## [0.3.3] - 2026-05-18

### Changed

- Added `Debug` coverage for every remaining public async wrapper in `src/async_api.rs`.
- Derived `Debug` for the zero-sized async entry points and added manual `Debug` impls for the future wrappers whose internal completion state is not directly debuggable.

## [0.3.2] - 2026-05-18

### Changed — quality pass (async / unsafe / hygiene)

- **async_api.rs**: wrapped `json_completion_cb` and `snapshot_handle_cb`
  with `doom_fish_utils::panic_safe::catch_user_panic`.  Previously a panic
  inside either callback would unwind across the Swift→Rust FFI boundary,
  which is undefined behaviour.
- **async_api.rs**: added `// SAFETY:` comments to all five `unsafe impl Send`
  blocks (`OwnedLocalSearch`, `OwnedDirections`, `OwnedSnapshotter`,
  `OwnedGeocodingRequest`, `OwnedReverseGeocodingRequest`) and to
  `unsafe impl Send for RawSendPtr`, documenting the thread-safety rationale
  for each MapKit service object.
- **async_api.rs**: added `// SAFETY:` comments to every `unsafe { }` block
  inside the two C callbacks.
- **private.rs**: added `# Safety` doc sections to the three `pub unsafe fn`
  helpers (`take_string`, `parse_json_ptr`, `unit_result`).
- **error.rs**: added `# Safety` doc section to `MapKitError::from_error_ptr`.
- **snapshotter.rs**: added `# Safety` doc section to
  `MKMapSnapshot::from_raw_ptr`.
- **Cargo.toml**: tightened the `doom-fish-utils` version range from `"0.1"`
  to `">=0.1, <0.3"` to give room for the next minor bump while keeping the
  constraint explicit.
- **README.md**: fixed broken intra-doc link `` [`Future`] `` →
  `` [`Future`][std::future::Future] `` (was generating a `rustdoc` warning
  on every `cargo doc` run).



### Changed — `@available` guard sweep (macOS 26.0+)

Added `@available(macOS 26.0, *)` attributes to every `@_cdecl` Swift bridge
thunk that references a macOS 26-only MapKit API, so the bridge compiles
cleanly against older SDKs (macOS 15 / Xcode 16) without runtime availability
checks in the body.

Guarded functions in `Geocoder.swift` (11 thunks):
- `mk_geocoding_request_new`
- `mk_geocoding_request_state_json`
- `mk_geocoding_request_set_region_json`
- `mk_geocoding_request_set_preferred_locale`
- `mk_geocoding_request_get_map_items_json`
- `mk_geocoding_request_cancel`
- `mk_reverse_geocoding_request_new_json`
- `mk_reverse_geocoding_request_state_json`
- `mk_reverse_geocoding_request_set_preferred_locale`
- `mk_reverse_geocoding_request_get_map_items_json`
- `mk_reverse_geocoding_request_cancel`

Guarded functions in `Async.swift` (2 thunks):
- `mk_geocoding_request_map_items_async`
- `mk_reverse_geocoding_request_map_items_async`

The affected APIs (`MKGeocodingRequest`, `MKReverseGeocodingRequest`,
`MKAddress`, `MKAddressRepresentations`) are all macOS 26.0+ additions.
Redundant inner `guard #available` / `if #available` blocks were removed from
the same functions since they are now unreachable.

## [0.3.0] - 2026-05-17

### Added — Tier-1 Async API (`async` feature)

New cargo feature `async` exposing executor-agnostic `Future` wrappers around
MapKit's completion-handler APIs.  Works with any async runtime (Tokio, async-std,
smol, `pollster`, …).

#### `MKLocalSearch` async
- `AsyncMKLocalSearch::search(&MKLocalSearchRequest) -> Result<LocalSearchStartFuture>` —
  wraps `MKLocalSearch.start(completionHandler:)`.
- `AsyncMKLocalSearch::search_points_of_interest(&MKLocalPointsOfInterestRequest) -> Result<LocalSearchStartFuture>` —
  companion API for `MKLocalPointsOfInterestRequest`.
- `AsyncMKLocalSearch::start(MKLocalSearch) -> LocalSearchStartFuture` — lower-level variant
  accepting a pre-built handle.

#### `MKDirections` async
- `AsyncMKDirections::calculate(MKDirections) -> DirectionsCalculateFuture` —
  wraps `MKDirections.calculate(completionHandler:)`.
- `AsyncMKDirections::calculate_eta(MKDirections) -> DirectionsEtaFuture` —
  wraps `MKDirections.calculateETA(completionHandler:)`.
- `AsyncMKDirections::calculate_from_request` / `calculate_eta_from_request` convenience variants.

#### `MKMapSnapshotter` async
- `AsyncMKMapSnapshotter::start(MKMapSnapshotter) -> SnapshotterStartFuture` —
  wraps `MKMapSnapshotter.start(completionHandler:)` on a background queue (no main run loop required).
- `AsyncMKMapSnapshotter::snapshot(&MKMapSnapshotOptions) -> Result<SnapshotterStartFuture>` —
  convenience variant.

#### `MKGeocodingRequest` async (macOS 26.0+)
- `AsyncMKGeocodingRequest::get_map_items(MKGeocodingRequest) -> GeocoderFuture` —
  wraps `MKGeocodingRequest.getMapItems(completionHandler:)`.
- `AsyncMKGeocodingRequest::geocode(&str) -> Result<GeocoderFuture>` — convenience.
- Note: `CLGeocoder` (deprecated predecessor) is not wrapped.

#### `MKReverseGeocodingRequest` async (macOS 26.0+)
- `AsyncMKReverseGeocodingRequest::get_map_items(MKReverseGeocodingRequest) -> ReverseGeocoderFuture`
- `AsyncMKReverseGeocodingRequest::reverse_geocode(MKCoordinate) -> Result<ReverseGeocoderFuture>`

#### Multi-fire delegate surfaces (Tier 2, deferred)
`MKLocalSearchCompleter` and `MKMapViewDelegate` use multi-fire delegate patterns
and are deferred to a Tier-2 Stream rollout.

#### Infrastructure
- New Swift bridge file `Async.swift` with `@_cdecl` thunks for each API.
- New `src/async_api.rs` module (behind `#[cfg(feature = "async")]`).
- `doom-fish-utils` added as a dependency (`AsyncCompletion` / `AsyncCompletionFuture`).
- `pollster` added as a dev-dependency.
- 3 new examples: `20_async_local_search`, `21_async_directions`, `22_async_snapshot`.
- 13 new tests in `tests/async_api_tests.rs` (all non-ignored tests pass).

## [0.2.3] - 2026-05-17

### Added

- GeoJSON decoding support via `MKGeoJSONDecoder`, `MKGeoJSONFeature`, `MKGeoJSONObject`, and typed geometry payloads.
- The remaining `MKGeometry.h` helpers/constants, including map-rect predicates/transforms, world/null constants, and string/meters conversions.
- `MKMapItemIdentifier`, `MKMapItemRequest`, MapKit launch-option constants, and typed `MKErrorCode` / `MKErrorDomain` helpers.
- Headless-safe Rust models/traits for `MKCompassButton`, `MKPitchControl`, `MKZoomControl`, `MKSelectionAccessory`, `MKMapItemDetailViewController`, `MKLookAroundViewController`, and `MKMapViewDelegate`.
- Smoke tests covering the new geometry, GeoJSON, map-item/error, and UI-surface APIs.

### Changed

- `COVERAGE_AUDIT.md` now verifies all 241 non-exempt public macOS 26.2 MapKit symbols (100% audited coverage, 0 remaining gaps).
- README and coverage documentation now describe the expanded headless-safe control/controller/delegate modeling.

## [0.2.2] - 2026-05-17

- Added `MKMapItemAnnotation`, `MKUserLocation`, `MKPinAnnotationView`, and `MKUserLocationView` wrappers for the remaining annotation-model/view gaps in the requested scope.
- Added `MKMultiPolyline`, `MKMultiPolygon`, `MKMultiPolylineRenderer`, and `MKMultiPolygonRenderer` wrappers plus generic `MKMapView` annotation/overlay insertion helpers and default annotation-view reuse identifiers.
- Expanded tests/examples for the new annotation and multi-overlay surfaces, and bumped the crate version to `0.2.2`.

## [0.2.1] - 2026-05-16

- Added `MKMapCamera`, `MKMapCameraBoundary`, `MKMapCameraZoomRange`, `MKMapConfiguration`, and the standard/hybrid/imagery configuration wrappers.
- Added `MKAnnotationView`, `MKMarkerAnnotationView`, overlay renderer/tile overlay wrappers, and `MKRoadWidthAtZoomScale`.
- Added `MKLocalSearchCompleter` bindings plus the remaining `MKPointOfInterestCategory` convenience constructors and `MKPointsOfInterestRequestMaxRadius` access.
- Added examples and smoke coverage for configuration/camera, local search completer, annotation views, overlay renderers, and point-of-interest requests.
- Updated `COVERAGE_AUDIT.md` to 167 verified macOS MapKit symbols (68.7% coverage).

## [0.2.0] - 2026-05-16

- Split the Swift bridge and Rust surface into logical modules for MapView, Annotation, Overlay, LocalSearch, Directions, Snapshotter, Geocoder, LookAround, PointOfInterest, Address, MKMapItem, ClusterAnnotation, and UserTrackingButton.
- Added headless-safe examples for every logical area plus smoke coverage.
- Added per-area test files covering constructors, round-trips, and service setup on macOS.
- Extended `MKMapItem`, local search, snapshotting, geocoding, and Look Around support to newer MapKit APIs.
- Added `COVERAGE.md` documenting implemented, partial, and skipped APIs from the audited headers.

## [0.1.0] - 2026-05-16

- Initial release with local search, directions, ETA, geometry helpers, and distance formatting.
