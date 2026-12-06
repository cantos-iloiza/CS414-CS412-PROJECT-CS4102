import 'package:flutter/material.dart';

import '../models/stray_report.dart';
import '../services/report_service.dart';
import '../services/response_service.dart';
import '../utils/app_colors.dart';
import '../widgets/report_card.dart';
import 'report_details_screen.dart';
import 'rescue_run_screen.dart';
import '../utils/responsive.dart';

/// Reports tab: the community reports bulletin (list + filters).
/// Reports come from the database (ReportService). Pull down to refresh.
class ReportsPage extends StatefulWidget {
  /// Switches back to the Map view (provided by ReportsSection).
  final VoidCallback? onViewMap;

  const ReportsPage({super.key, this.onViewMap});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  // null = All
  final Map<String, Urgency?> _filters = {
    'All': null,
    'Urgent': Urgency.urgent,
    'Needs Help': Urgency.needsHelp,
    'Sighted': Urgency.sighted,
  };
  String _selected = 'All';

  @override
  void initState() {
    super.initState();
    ReportService.ensureLoaded();
  }

  /// Animals that still need help. Rescued ones are hidden here (they stay
  /// in My Reports and My Responses).
  List<StrayReport> _visible(List<StrayReport> reports) {
    final urgency = _filters[_selected];
    return reports
        .where((r) => r.status != RescueStatus.rescued)
        .where((r) => urgency == null || r.urgency == urgency)
        .toList();
  }

  void _openDetails(StrayReport report) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetailsScreen(
          report: report,
          onChanged: (_) {}, // the list updates itself (ReportService)
        ),
      ),
    );
  }

  void _openRunPlanner() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const RescueRunScreen()),
    );
  }

  /// "Plan my run" card. Only Verified Rescuers see it.
  Widget _runPlannerCard() {
    return ListenableBuilder(
      listenable: ResponseService.changes,
      builder: (context, _) {
        if (!ResponseService.isCurrentVerified) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Material(
            color: kPeach,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _openRunPlanner,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const Icon(Icons.alt_route, color: kBlue),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Plan my run',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: kNavy,
                            ),
                          ),
                          Text(
                            'Pick reports and get the best order to visit them',
                            style: TextStyle(fontSize: 12, color: kHintGray),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: kBlue),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Message in the middle of the list area (still scrollable, so
  /// pull-to-refresh works).
  Widget _message(String text, {bool showRetry = false}) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: kHintGray),
          ),
        ),
        if (showRetry)
          Center(
            child: TextButton(
              onPressed: ReportService.load,
              child: const Text('Try again'),
            ),
          ),
      ],
    );
  }

  Widget _list() {
    return ListenableBuilder(
      listenable: ReportService.changes,
      builder: (context, _) {
        if (!ReportService.isLoaded) {
          if (ReportService.loadError != null) {
            return _message(ReportService.loadError!, showRetry: true);
          }
          return const Center(child: CircularProgressIndicator());
        }

        final items = _visible(ReportService.all);
        if (items.isEmpty) return _message('No reports yet');

        return ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length,
          itemBuilder: (_, i) => ReportCard(
            report: items[i],
            onTap: () => _openDetails(items[i]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(context.hPad, 8, context.hPad, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reports',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: kNavy,
                ),
              ),
              ElevatedButton.icon(
                onPressed: widget.onViewMap,
                icon: const Icon(Icons.map_outlined, size: 18),
                label: const Text(
                  'View Map',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
              ),
            ],
          ),
          _runPlannerCard(),
          const SizedBox(height: 12),
          // All four filters on one line; each chip takes an equal share.
          Row(
            children: [
              for (final f in _filters.keys) ...[
                if (f != _filters.keys.first) const SizedBox(width: 6),
                Expanded(
                  child: ChoiceChip(
                    label: SizedBox(
                      width: double.infinity,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          f,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _selected == f ? Colors.white : kBlue,
                          ),
                        ),
                      ),
                    ),
                    selected: _selected == f,
                    showCheckmark: false,
                    selectedColor: kBlue,
                    backgroundColor: kSurfaceWhite,
                    side: const BorderSide(color: kBlue),
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    labelPadding: EdgeInsets.zero,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    onSelected: (_) => setState(() => _selected = f),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: RefreshIndicator(
              color: kBlue,
              onRefresh: ReportService.load,
              child: _list(),
            ),
          ),
        ],
      ),
    );
  }
}