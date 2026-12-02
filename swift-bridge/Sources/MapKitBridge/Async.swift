import Foundation
import MapKit

// MARK: - Async bridge for MapKit completion-handler APIs

private func completeJSON<Response, Payload: Encodable>(
    _ response: Response?,
    error: Error?,
    missing: String,
    _ callback: @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafeMutableRawPointer) -> Void,
    _ context: UnsafeMutableRawPointer,
    encode: (Response) -> Payload
) {
    guard let response else {
        (error?.localizedDescription ?? missing).withCString { callback(nil, $0, context) }
        return
    }
    do {
        let json = try mkrEncodeJSON(encode(response))
        json.withCString { callback($0, nil, context) }
    } catch {
        error.localizedDescription.withCString { callback(nil, $0, context) }
    }
}

// MARK: MKLocalSearch.start

@_cdecl("mk_local_search_start_async")
public func mk_local_search_start_async(
    _ search: UnsafeMutableRawPointer?,
    _ cb: @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafeMutableRawPointer) -> Void,
    _ ctx: UnsafeMutableRawPointer
) {
    guard let search else {
        "missing MKLocalSearch".withCString { cb(nil, $0, ctx) }
        return
    }
    let unmanaged = Unmanaged<MKLocalSearch>.fromOpaque(search).retain()
    DispatchQueue.main.async {
        unmanaged.takeUnretainedValue().start { response, error in
            defer { unmanaged.release() }
            completeJSON(
                response, error: error, missing: "MKLocalSearch.start failed without response",
                cb, ctx, encode: mkrEncodeLocalSearchResponse
            )
        }
    }
}

// MARK: MKDirections.calculate

@_cdecl("mk_directions_calculate_async")
public func mk_directions_calculate_async(
    _ directions: UnsafeMutableRawPointer?,
    _ cb: @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafeMutableRawPointer) -> Void,
    _ ctx: UnsafeMutableRawPointer
) {
    guard let directions else {
        "missing MKDirections".withCString { cb(nil, $0, ctx) }
        return
    }
    let unmanaged = Unmanaged<MKDirections>.fromOpaque(directions).retain()
    DispatchQueue.main.async {
        unmanaged.takeUnretainedValue().calculate { response, error in
            defer { unmanaged.release() }
            completeJSON(
                response, error: error, missing: "MKDirections.calculate failed without response",
                cb, ctx, encode: mkrEncodeDirectionsResponse
            )
        }
    }
}

// MARK: MKDirections.calculateETA

@_cdecl("mk_directions_calculate_eta_async")
public func mk_directions_calculate_eta_async(
    _ directions: UnsafeMutableRawPointer?,
    _ cb: @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafeMutableRawPointer) -> Void,
    _ ctx: UnsafeMutableRawPointer
) {
    guard let directions else {
        "missing MKDirections".withCString { cb(nil, $0, ctx) }
        return
    }
    let unmanaged = Unmanaged<MKDirections>.fromOpaque(directions).retain()
    DispatchQueue.main.async {
        unmanaged.takeUnretainedValue().calculateETA { response, error in
            defer { unmanaged.release() }
            completeJSON(
                response, error: error, missing: "MKDirections.calculateETA failed without response",
                cb, ctx, encode: mkrEncodeETAResponse
            )
        }
    }
}

// MARK: MKMapSnapshotter.start
// Does NOT require @MainActor — snapshotter accepts a background DispatchQueue.

@_cdecl("mk_map_snapshotter_start_async")
public func mk_map_snapshotter_start_async(
    _ snapshotter: UnsafeMutableRawPointer?,
    _ cb: @convention(c) (UnsafeMutableRawPointer?, UnsafePointer<CChar>?, UnsafeMutableRawPointer) -> Void,
    _ ctx: UnsafeMutableRawPointer
) {
    guard let snapshotter else {
        "missing MKMapSnapshotter".withCString { cb(nil, $0, ctx) }
        return
    }
    let unmanaged = Unmanaged<MKMapSnapshotter>.fromOpaque(snapshotter).retain()
    let queue = DispatchQueue.global(qos: .userInitiated)
    queue.async {
        unmanaged.takeUnretainedValue().start(with: queue) { snapshot, error in
            defer { unmanaged.release() }
            if let snapshot {
                cb(mkrRetain(snapshot), nil, ctx)
            } else {
                let message = error?.localizedDescription ?? "MKMapSnapshotter.start failed without snapshot"
                message.withCString { cb(nil, $0, ctx) }
            }
        }
    }
}

// MARK: MKGeocodingRequest.getMapItems (macOS 26.0+)

@available(macOS 26.0, *)
@_cdecl("mk_geocoding_request_map_items_async")
public func mk_geocoding_request_map_items_async(
    _ request: UnsafeMutableRawPointer?,
    _ cb: @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafeMutableRawPointer) -> Void,
    _ ctx: UnsafeMutableRawPointer
) {
    guard let request else {
        "missing MKGeocodingRequest".withCString { cb(nil, $0, ctx) }
        return
    }
    let unmanaged = Unmanaged<MKGeocodingRequest>.fromOpaque(request).retain()
    DispatchQueue.main.async {
        unmanaged.takeUnretainedValue().getMapItems { mapItems, error in
            defer { unmanaged.release() }
            completeJSON(
                mapItems, error: error, missing: "MKGeocodingRequest.getMapItems failed without items",
                cb, ctx
            ) {
                $0.map(mkrEncodeMapItem)
            }
        }
    }
}

// MARK: MKReverseGeocodingRequest.getMapItems (macOS 26.0+)

@available(macOS 26.0, *)
@_cdecl("mk_reverse_geocoding_request_map_items_async")
public func mk_reverse_geocoding_request_map_items_async(
    _ request: UnsafeMutableRawPointer?,
    _ cb: @convention(c) (UnsafePointer<CChar>?, UnsafePointer<CChar>?, UnsafeMutableRawPointer) -> Void,
    _ ctx: UnsafeMutableRawPointer
) {
    guard let request else {
        "missing MKReverseGeocodingRequest".withCString { cb(nil, $0, ctx) }
        return
    }
    let unmanaged = Unmanaged<MKReverseGeocodingRequest>.fromOpaque(request).retain()
    DispatchQueue.main.async {
        unmanaged.takeUnretainedValue().getMapItems { mapItems, error in
            defer { unmanaged.release() }
            completeJSON(
                mapItems, error: error, missing: "MKReverseGeocodingRequest.getMapItems failed without items",
                cb, ctx
            ) {
                $0.map(mkrEncodeMapItem)
            }
        }
    }
}
