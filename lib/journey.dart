import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

Future<void> locationPermission() async {
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied)
    permission = await Geolocator.requestPermission();
  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    throw StateError('Allow location access to continue.');
  }
}

Future<GeoPoint> currentGps() async {
  await locationPermission();
  final position = await Geolocator.getCurrentPosition(
      locationSettings:
          const LocationSettings(timeLimit: Duration(seconds: 20)));
  return GeoPoint(position.latitude, position.longitude);
}

LatLng coordinate(GeoPoint p) => LatLng(p.latitude, p.longitude);

class JourneyMap extends StatelessWidget {
  final LatLng destination;
  final LatLng? truck;
  final List<LatLng> path;
  final bool provider;
  const JourneyMap(
      {super.key,
      required this.destination,
      this.truck,
      this.path = const [],
      this.provider = false});

  @override
  Widget build(BuildContext context) {
    final points = [destination, if (truck != null) truck!, ...path];
    final directions = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      if (!provider && truck != null)
        'origin': '${truck!.latitude},${truck!.longitude}',
      'travelmode': 'driving',
    });
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: SizedBox(
              height: 320,
              child: FlutterMap(
                key: ValueKey((destination, truck, path.length)),
                options: MapOptions(
                  initialCenter: destination,
                  initialZoom: 15,
                  initialCameraFit: points.any((p) => p != destination)
                      ? CameraFit.coordinates(
                          coordinates: points,
                          padding: const EdgeInsets.all(48),
                          maxZoom: 16)
                      : null,
                  interactionOptions: const InteractionOptions(
                      flags:
                          InteractiveFlag.all & ~InteractiveFlag.scrollWheelZoom),
                ),
                children: [
                  TileLayer(
                      urlTemplate:
                          'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
                      maxNativeZoom: 19),
                  if (path.length > 1)
                    PolylineLayer(polylines: [
                      Polyline(
                          points: path,
                          strokeWidth: 5,
                          color: const Color(0xff037d96))
                    ]),
                  MarkerLayer(markers: [
                    Marker(
                        point: destination,
                        width: 42,
                        height: 42,
                        child: const Icon(Icons.location_on_rounded,
                            color: Color(0xffc02535), size: 40)),
                    if (truck != null)
                      Marker(
                          point: truck!,
                          width: 38,
                          height: 38,
                          child: const CircleAvatar(
                              backgroundColor: Color(0xff102e3c),
                              child: Icon(Icons.local_shipping_rounded,
                                  color: Color(0xffffb53c)))),
                  ]),
                  Align(
                      alignment: Alignment.bottomRight,
                      child: ColoredBox(
                          color: Colors.white,
                          child: Text(
                              '© Esri · HERE · Garmin · OpenStreetMap contributors',
                              style: const TextStyle(fontSize: 10)))),
                ],
              ))),
      const SizedBox(height: 10),
      Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(provider ? 'Customer location' : 'Your location',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            if (provider || truck != null)
              OutlinedButton.icon(
                onPressed: () =>
                    launchUrl(directions, mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.directions),
                label: const Text('Route in Google Maps'),
              ),
          ]),
    ]);
  }
}

class LiveJourney extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> request;
  final bool provider;
  final bool travelling;
  const LiveJourney(
      {super.key,
      required this.request,
      required this.provider,
      required this.travelling});
  @override
  State<LiveJourney> createState() => _LiveJourneyState();
}

class _LiveJourneyState extends State<LiveJourney> {
  StreamSubscription<Position>? watchId;
  DateTime? lastSent;
  String? error;
  final path = <LatLng>[];
  late final location =
      widget.request.collection('private').doc('location').snapshots();
  late final tracking = widget.request.collection('private').doc('tracking');
  late final positions = tracking.snapshots();

  @override
  void initState() {
    super.initState();
    if (widget.provider && widget.travelling) start();
  }

  @override
  void didUpdateWidget(LiveJourney oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.provider && widget.travelling && !oldWidget.travelling) start();
  }

  void start() {
    if (watchId != null) return;
    error = null;
    locationPermission().then((_) {
      if (!mounted || watchId != null) return;
      watchId = Geolocator.getPositionStream(
              locationSettings:
                  const LocationSettings(accuracy: LocationAccuracy.high))
          .listen((position) {
        final now = DateTime.now();
        if (lastSent != null &&
            now.difference(lastSent!) < const Duration(seconds: 5)) return;
        lastSent = now;
        tracking.set({
          'point': GeoPoint(position.latitude, position.longitude),
          'updated': FieldValue.serverTimestamp()
        }).catchError((Object e) {
          if (mounted)
            setState(() => error = 'GPS update failed. Check your connection.');
        });
      }, onError: (Object e) => gpsError());
    }).catchError((Object e) => gpsError());
  }

  void gpsError() {
    if (!mounted) return;
    stop();
    setState(() => error = 'Allow location access to share your position.');
  }

  void stop() {
    watchId?.cancel();
    watchId = null;
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
        stream: location,
        builder: (_, snapshot) {
          if (snapshot.hasError) return const Text('Location unavailable.');
          final target = snapshot.data?.data()?['point'] as GeoPoint?;
          if (target == null) return const LinearProgressIndicator();
          return StreamBuilder(
              stream: positions,
              builder: (_, updates) {
                final data = updates.data?.data();
                final point = data?['point'] as GeoPoint?;
                final truck = point == null ? null : coordinate(point);
                if (truck != null && (path.isEmpty || path.last != truck)) {
                  path.add(truck);
                  if (path.length > 200) path.removeAt(0);
                }
                final updated = data?['updated'] as Timestamp?;
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 18),
                      JourneyMap(
                          destination: coordinate(target),
                          truck: truck,
                          path: path,
                          provider: widget.provider),
                      if (widget.travelling) ...[
                        if (error != null) Text(error!),
                        if (widget.provider && watchId == null)
                          TextButton(
                              onPressed: () => setState(start),
                              child: const Text('Retry GPS')),
                        if (updated != null)
                          Text(
                              'Last GPS update: ${updated.toDate().toLocal().toString().split('.').first}'),
                        if (truck == null)
                          const Text('Waiting for provider GPS.'),
                        if (truck != null)
                          const Text(
                              'Blue line: distance travelled since opening this map.'),
                      ],
                    ]);
              });
        },
      );
}

class DemoJourney extends StatefulWidget {
  final bool travelling;
  final bool provider;
  const DemoJourney(
      {super.key, required this.travelling, required this.provider});
  @override
  State<DemoJourney> createState() => _DemoJourneyState();
}

class _DemoJourneyState extends State<DemoJourney> {
  static const route = [
    LatLng(6.926427, 79.852667),
    LatLng(6.924297, 79.852753),
    LatLng(6.921059, 79.853182),
    LatLng(6.916969, 79.854212),
    LatLng(6.915350, 79.854727),
    LatLng(6.913050, 79.855328),
    LatLng(6.911857, 79.855585),
    LatLng(6.912027, 79.861336),
    LatLng(6.911857, 79.866400),
    LatLng(6.911771, 79.870434),
  ];
  int step = 0;
  Timer? timer;
  @override
  void didUpdateWidget(DemoJourney oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.travelling && !oldWidget.travelling) {
      timer = Timer.periodic(const Duration(seconds: 2), (t) {
        setState(() => step++);
        if (step == route.length - 1) t.cancel();
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 16),
        Text(step == route.length - 1
            ? 'Truck arrived · Demo'
            : 'Simulated journey · Colombo'),
        const SizedBox(height: 8),
        JourneyMap(
            destination: route.last,
            truck: route[step],
            path: route.sublist(step),
            provider: widget.provider),
      ]);
}
