import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/stray_report.dart';
import '../services/report_service.dart';
import '../utils/app_colors.dart';
import '../utils/report_style.dart';
import '../utils/rescue_planner.dart';
import '../utils/responsive.dart';
import '../widgets/location_banner.dart';
import 'report_details_screen.dart';

// ===============================
// PLAN MY RUN (Verified Rescuers)
// ===============================
// Step 1: pick up to 10 open reports.
// Step 2: A* (lib/utils/rescue_planner.dart) gives the best visiting order,
// shown on a map and as a numbered list, with a Google Maps route.

class RescueRunScreen extends StatefulWidget {
  const RescueRunScreen({super.key});

  @override
  State<RescueRunScreen> createState() => _RescueRunScreenState();
}

class _RescueRunScreenState extends State<RescueRunScreen> {
  final Set<String> _selected = {};

  // Result (null = still picking reports).
  RunPlan? _plan;
  RunPlan? _nearestPlan; // the simple "closest first" order, for comparison
  List<StrayReport> _planned = [];
  LatLng? _start;

  @override
  void initState() {
    super.initState();
    ReportService.ensureLoaded();
  }

  /// Open reports, closest first (unknown distance last).
  List<StrayReport> get _open {
    final list =
        ReportService.all.where((r) => r.status != RescueStatus.rescued).toList();
    list.sort((a, b) =>
        (a.distanceKm ?? double.infinity).compareTo(b.distanceKm ?? double.infinity));
    return list;
  }

  bool get _hasLocation => ReportService.myLat != null;

  void _toggle(StrayReport r) {
    setState(() {
      if (_selected.contains(r.id)) {
        _selected.remove(r.id);
      } else if (_selected.length < RescuePlanner.maxStops) {
        _selected.add(r.id);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pick at most ${RescuePlanner.maxStops} reports.'),
          ),
        );
      }
    });
  }

  void _makePlan() {
    final picked = _open.where((r) => _selected.contains(r.id)).toList();
    final double lat = ReportService.myLat!, lng = ReportService.myLng!;
    final stops = picked.map(PlanStop.fromReport).toList();
    setState(() {
      _planned = picked;
      _start = LatLng(lat, lng);
      _plan = RescuePlanner.plan(startLat: lat, startLng: lng, stops: stops);
      _nearestPlan = RescuePlanner.nearestNeighbor(
          startLat: lat, startLng: lng, stops: stops);
    });
  }

  void _openDetails(StrayReport report) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetailsScreen(report: report, onChanged: (_) {}),
      ),
    );
  }

  /// The whole run in Google Maps (start, stops in order).
  Future<void> _openInMaps() async {
    final ordered = [for (final i in _plan!.order) _planned[i]];
    String at(double lat, double lng) => '$lat,$lng';
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'origin': at(_start!.latitude, _start!.longitude),
      'destination': at(ordered.last.lat, ordered.last.lng),
      if (ordered.length > 1)
        'waypoints': ordered
            .sublist(0, ordered.length - 1)
            .map((r) => at(r.lat, r.lng))
            .join('|'),
      'travelmode': 'driving',
    });
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps.')),
      );
    }
  }

  // ------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    // Android back: from the result, go back to picking reports first.
    return PopScope(
      canPop: _plan == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _plan = null);
      },
      child: Scaffold(
      backgroundColor: kCream,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: context.hPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Row(
                children: [
                  IconButton(
                    onPressed: () {
                      if (_plan != null) {
                        setState(() => _plan = null); // back to picking
                      } else {
                        Navigator.pop(context);
                      }
                    },
                    icon: const Icon(Icons.arrow_back_ios_new, color: kBlue),
                  ),
                  Expanded(
                    child: Text(
                      _plan == null ? 'Plan my run' : 'Your rescue run',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: kNavy,
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: ListenableBuilder(
                  listenable: ReportService.changes,
                  builder: (context, _) =>
                      _plan == null ? _picker() : _result(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
    );
  }

  // ------------------------------------------------------------- step 1

  Widget _picker() {
    final open = _open;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text(
            'Pick the reports you can cover in one trip. Pawnder finds the '
            'order that gets help to every animal soonest, giving Urgent '
            'cases more weight.',
            style: TextStyle(color: kHintGray, fontSize: 13.5, height: 1.35),
          ),
        ),
        const LocationBanner(),
        Expanded(
          child: !ReportService.isLoaded
              ? const Center(child: CircularProgressIndicator())
              : open.isEmpty
                  ? Center(
                      child: Text('No open reports right now.',
                          style: TextStyle(color: kHintGray)),
                    )
                  : ListView.builder(
                      itemCount: open.length,
                      itemBuilder: (_, i) => _pickTile(open[i]),
                    ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton.icon(
            onPressed:
                _hasLocation && _selected.length >= 2 ? _makePlan : null,
            icon: const Icon(Icons.alt_route, size: 20),
            label: Text(
              !_hasLocation
                  ? 'Turn on location to plan'
                  : _selected.length < 2
                      ? 'Pick at least 2 reports'
                      : 'Plan my run (${_selected.length} of ${RescuePlanner.maxStops})',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: kBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _pickTile(StrayReport r) {
    final bool on = _selected.contains(r.id);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: kCardColor,
        border: Border.all(color: on ? kBlue : kCardBorder, width: on ? 1.6 : 1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: CheckboxListTile(
        value: on,
        onChanged: (_) => _toggle(r),
        activeColor: kBlue,
        controlAffinity: ListTileControlAffinity.leading,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          r.title,
          style: TextStyle(fontWeight: FontWeight.w700, color: kNavy),
        ),
        subtitle: Text(
          [
            r.urgency.label,
            if (r.distanceKm != null) '${r.distanceKm!.toStringAsFixed(1)} km away',
            r.location,
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: kHintGray, fontSize: 12.5),
        ),
        secondary: Icon(Icons.circle, size: 14, color: urgencyColor(r.urgency)),
      ),
    );
  }

  // ------------------------------------------------------------- step 2

  Widget _result() {
    final plan = _plan!;
    final ordered = [for (final i in plan.order) _planned[i]];
    return ListView(
      children: [
        SizedBox(height: 260, child: _routeMap(ordered)),
        const SizedBox(height: 12),
        _summaryCard(plan, ordered),
        const SizedBox(height: 12),
        for (int k = 0; k < ordered.length; k++)
          _stopTile(k + 1, ordered[k], plan.arrivalKm[k]),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: _openInMaps,
            icon: const Icon(Icons.directions, size: 20),
            label: const Text('Open route in Google Maps',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            style: ElevatedButton.styleFrom(
              backgroundColor: kBlue,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _plan = null),
          child: const Text('Change reports',
              style: TextStyle(color: kBlue, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _routeMap(List<StrayReport> ordered) {
    final start = _start!;
    final points = [start, ...ordered.map((r) => LatLng(r.lat, r.lng))];
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: FlutterMap(
        options: MapOptions(
          initialCameraFit: CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(points),
            padding: const EdgeInsets.all(36),
            maxZoom: 16,
          ),
          minZoom: 3,
          maxZoom: 19,
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.paw_kie',
          ),
          PolylineLayer(
            polylines: [
              Polyline(points: points, strokeWidth: 4, color: kBlue),
            ],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: start,
                width: 22,
                height: 22,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF2F80ED),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
              for (int k = 0; k < ordered.length; k++)
                Marker(
                  point: LatLng(ordered[k].lat, ordered[k].lng),
                  width: 30,
                  height: 30,
                  child: _numberBadge(k + 1, ordered[k].urgency),
                ),
            ],
          ),
          const SimpleAttributionWidget(
            source: Text('OpenStreetMap contributors'),
            alignment: Alignment.bottomRight,
          ),
        ],
      ),
    );
  }

  Widget _numberBadge(int n, Urgency u, {double size = 30}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: urgencyColor(u),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Text(
        '$n',
        style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
      ),
    );
  }

  Widget _summaryCard(RunPlan plan, List<StrayReport> ordered) {
    final nn = _nearestPlan!;
    final double saved = nn.cost > 0 ? (nn.cost - plan.cost) / nn.cost * 100 : 0;
    final String compare = saved >= 1
        ? 'Animals wait ${saved.toStringAsFixed(0)}% less than if you just '
            'went to the closest report each time.'
        : 'Here the best order is the same as going to the closest report '
            'each time.';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kPeach,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${ordered.length} stops · ${plan.totalKm.toStringAsFixed(1)} km '
            '(straight line)',
            style: TextStyle(
                fontWeight: FontWeight.w800, fontSize: 16, color: kNavy),
          ),
          const SizedBox(height: 4),
          Text(compare, style: TextStyle(color: kNavy, height: 1.35)),
          const SizedBox(height: 4),
          Text(
            'Real roads are longer, so check the route in Google Maps.',
            style: TextStyle(color: kHintGray, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _stopTile(int n, StrayReport r, double km) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: kCardColor,
        border: Border.all(color: kCardBorder),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListTile(
        onTap: () => _openDetails(r),
        leading: _numberBadge(n, r.urgency, size: 34),
        title: Text(r.title,
            style: TextStyle(fontWeight: FontWeight.w700, color: kNavy)),
        subtitle: Text(
          '${r.urgency.label} · ${r.location}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: kHintGray, fontSize: 12.5),
        ),
        trailing: Text(
          '${km.toStringAsFixed(1)} km',
          style: TextStyle(color: kNavy, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}
