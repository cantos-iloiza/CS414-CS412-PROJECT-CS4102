import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../utils/app_colors.dart';
import '../utils/date_format.dart';
import '../utils/responsive.dart';
import '../utils/theme_controller.dart';
import '../widgets/status_chip.dart';
import 'report_stray.dart';

/// Insights: rabies data for ASEAN (WHO), loaded from assets/insights.json.
/// The JSON is made by data_science/export_insights.py.
class InsightsPage extends StatefulWidget {
  const InsightsPage({super.key});

  @override
  State<InsightsPage> createState() => _InsightsPageState();
}

// Same soft card shadow and border as the Home screen cards.
BoxDecoration _cardDecoration() => BoxDecoration(
  color: kCardColor,
  border: Border.all(color: kCardBorder),
  boxShadow: const [
    BoxShadow(
      color: Color(0x14C4531F),
      blurRadius: 10,
      offset: Offset(0, 3),
    ),
  ],
  borderRadius: BorderRadius.circular(12),
);

/// Accent for text and bars: dark orange, or the lighter orange in dark mode
/// (same rule as the About page).
Color get _accent => isDarkMode ? kDarkAccent : kBlue;

/// Muted bar color for the countries that are not the Philippines.
Color get _muted => kHintGray.withValues(alpha: 0.45);

/// 1508 -> "1,508"
String _fmtInt(num n) => n.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
);

class _InsightsPageState extends State<InsightsPage> {
  late Future<_Insights> _future;

  String _country = 'Philippines'; // selected chip in "Rabies over time"
  bool _perMillion = false; // "How ASEAN compares" switch
  final Set<int> _expanded = {}; // headline cards that are open

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Insights> _load() async {
    final String raw = await rootBundle.loadString('assets/insights.json');
    return _Insights.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  void _retry() => setState(() => _future = _load());

  void _openReportStray() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ReportStrayPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: kCream,
      appBar: AppBar(
        backgroundColor: kCream,
        foregroundColor: kNavy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Insights',
          style: TextStyle(color: kNavy, fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: isDark ? Colors.white24 : const Color(0xFFF0E2D6),
          ),
        ),
      ),
      body: FutureBuilder<_Insights>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || !snap.hasData) {
            return Padding(
              padding: EdgeInsets.fromLTRB(context.hPad, 20, context.hPad, 20),
              child: _infoBox(
                Icons.error_outline,
                'Could not load the insights data.',
                onRetry: _retry,
              ),
            );
          }
          return _content(snap.data!);
        },
      ),
    );
  }

  Widget _content(_Insights data) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(context.hPad, 20, context.hPad, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(data),
          const SizedBox(height: 15),
          _headlineGrid(data.headlines),
          const SizedBox(height: 30),
          _sectionTitle(
            'Rabies over time',
            'Reported human rabies deaths per year. Pick a country.',
          ),
          const SizedBox(height: 12),
          _countryChips(data.countries),
          const SizedBox(height: 12),
          _timeChart(data.countryNamed(_country) ?? data.countries.first),
          const SizedBox(height: 30),
          _sectionTitle(
            'How ASEAN compares',
            'Reported deaths in ${data.rankingYears}. Tap a bar for the exact number.',
          ),
          const SizedBox(height: 12),
          _comparison(data),
          const SizedBox(height: 30),
          _sectionTitle(
            'Why reporting strays matters',
            'What this means for the animals around you.',
          ),
          const SizedBox(height: 15),
          _whyItMatters(data.whyItMatters),
          const SizedBox(height: 30),
          _notes(data),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // a. HEADER
  // ---------------------------------------------------------------------------
  Widget _header(_Insights data) {
    final DateTime? updated = DateTime.tryParse(data.updated);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          data.title,
          'What WHO data says about rabies in the Philippines and its neighbors.',
        ),
        if (updated != null) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(Icons.update, size: 14, color: kHintGray),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Updated ${formatDate(updated)}',
                  style: TextStyle(color: kHintGray, fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  // Home screen section header: 18 / w800 title and a 13px gray subtitle.
  Widget _sectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: kNavy,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: TextStyle(color: kHintGray, fontSize: 13)),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // b. HEADLINE CARDS (2 columns, tap to expand)
  // ---------------------------------------------------------------------------
  Widget _headlineGrid(List<_Headline> headlines) {
    final List<Widget> rows = [];
    for (int i = 0; i < headlines.length; i += 2) {
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _headlineCard(i, headlines[i])),
              const SizedBox(width: 12),
              Expanded(
                child: i + 1 < headlines.length
                    ? _headlineCard(i + 1, headlines[i + 1])
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...rows,
        Row(
          children: [
            Icon(Icons.touch_app_outlined, size: 14, color: kHintGray),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                'Tap a card to see what it means.',
                style: TextStyle(color: kHintGray, fontSize: 12),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _headlineCard(int index, _Headline h) {
    final bool open = _expanded.contains(index);
    void toggle() => setState(() => open ? _expanded.remove(index) : _expanded.add(index));

    return Semantics(
      button: true,
      expanded: open,
      label: '${h.value} ${h.label}. ${open ? h.detail : 'Tap to read more.'}',
      onTap: toggle,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: toggle,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            decoration: _cardDecoration(),
            child: Container(
              constraints: const BoxConstraints(minHeight: 140),
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          h.value,
                          style: TextStyle(
                            color: _accent,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: const Duration(milliseconds: 250),
                        child: Icon(Icons.expand_more, color: kHintGray, size: 22),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    h.label,
                    style: TextStyle(
                      color: kNavy,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                  // The detail sentence slides open below the label.
                  AnimatedSize(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    alignment: Alignment.topLeft,
                    child: open
                        ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        h.detail,
                        style: TextStyle(
                          color: kHintGray,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    )
                        : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // c. RABIES OVER TIME (country chips + yearly bar chart)
  // ---------------------------------------------------------------------------

  // Chips styled like the Adopt screen's filter chips.
  Widget _countryChips(List<_Country> countries) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: countries.map((c) {
          final bool selected = c.name == _country;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Semantics(
              label: c.rabiesFree ? '${c.name}, rabies-free' : c.name,
              selected: selected,
              child: ChoiceChip(
                label: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(c.name),
                    if (c.rabiesFree) ...[
                      const SizedBox(width: 6),
                      const StatusChip(
                        label: 'rabies-free',
                        color: kTeal,
                        fontSize: 9,
                      ),
                    ],
                  ],
                ),
                selected: selected,
                showCheckmark: false,
                // Compact sideways like the Adopt chips, but full height so
                // the tap area stays 48px (compact would shrink it to 40px).
                visualDensity: const VisualDensity(horizontal: -4, vertical: 0),
                // Keep the 48px tap area on web/desktop too (default there is smaller).
                materialTapTargetSize: MaterialTapTargetSize.padded,
                selectedColor: kNavyFill,
                backgroundColor: kPeach,
                side: BorderSide.none,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : kNavy,
                  fontSize: 12,
                ),
                onSelected: (_) => setState(() => _country = c.name),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _timeChart(_Country country) {
    if (country.rabiesFree) return _rabiesFreeCard(country);

    final int maxDeaths = country.series
        .map((p) => p.deaths ?? 0)
        .fold(0, math.max);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _legend(),
          const SizedBox(height: 8),
          // Bars grow from 0 when the screen opens and when the country changes
          // (a new key restarts the animation).
          TweenAnimationBuilder<double>(
            key: ValueKey(country.name),
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => Column(
              children: country.series
                  .map((p) => _yearBar(country, p, maxDeaths, t))
                  .toList(),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap a bar for details.',
            style: TextStyle(color: kHintGray, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _yearBar(_Country country, _YearPoint p, int maxDeaths, double t) {
    final String value = p.deaths == null ? '' : _fmtInt(p.deaths!);
    final (_BarStyle style, String text) = switch (p.status) {
      'excluded' => (_BarStyle.outlined, '$value · excluded'),
      'no_data' => (_BarStyle.placeholder, 'no data'),
      _ => (_BarStyle.solid, value),
    };

    return _BarRow(
      label: '${p.year}',
      labelWidth: 44,
      fraction: maxDeaths == 0 ? 0 : (p.deaths ?? 0) / maxDeaths,
      progress: t,
      style: style,
      color: _accent,
      valueText: text,
      valueMuted: p.status != 'ok',
      semanticsLabel: '${p.year}: ${p.status == 'no_data' ? 'no data' : '$value deaths'}'
          '${p.status == 'excluded' ? ', excluded as a likely reporting error' : ''}. '
          'Tap for details.',
      onTap: () => _showYearSheet(country, p),
    );
  }

  Widget _legend() {
    Widget item(_BarStyle style, String text) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BarRow.bar(style, _accent, style == _BarStyle.placeholder ? 16 : 22),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: TextStyle(color: kNavy, fontSize: 12)),
        ),
      ],
    );

    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        item(_BarStyle.solid, 'Reported'),
        item(_BarStyle.outlined, 'Excluded (likely error)'),
        item(_BarStyle.placeholder, 'No data'),
      ],
    );
  }

  Widget _rabiesFreeCard(_Country country) {
    final int years = country.series.where((p) => p.status != 'no_data').length;
    return _guidelineCard(
      icon: Icons.verified_outlined,
      iconColor: kTeal,
      title: 'No rabies deaths reported',
      children: [
        Text(
          '${country.name} has eliminated dog rabies, so it reports no human '
              'rabies deaths. It sent data to WHO for $years of the years shown.',
          style: TextStyle(color: kHintGray, fontSize: 12, height: 1.5),
        ),
      ],
    );
  }

  void _showYearSheet(_Country country, _YearPoint p) {
    final String deaths = p.deaths == null ? '' : _fmtInt(p.deaths!);
    final (String headline, String explain, String chip, Color chipColor) =
    switch (p.status) {
      'excluded' => (
      '$deaths reported deaths',
      '${country.name} reported $deaths deaths for ${p.year}, far below its '
          'usual yearly count. This is probably a reporting error, so it is '
          'left out of the trend.',
      'Excluded',
      kHintGray,
      ),
      'no_data' => (
      'No data',
      '${country.name} did not report rabies deaths to WHO for ${p.year}. '
          'This does not mean there were no deaths.',
      'No data',
      kHintGray,
      ),
      _ => (
      '$deaths reported deaths',
      'This is the number of human rabies deaths ${country.name} reported '
          'to WHO for ${p.year}.',
      'Reported',
      kTeal,
      ),
    };
    _showSheet('${country.name} · ${p.year}', headline, explain, chip, chipColor);
  }

  // Bottom sheet in the same style as the Adoption details sheet.
  void _showSheet(
      String title,
      String headline,
      String explain,
      String chip,
      Color chipColor,
      ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: kSurfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(context.hPad, 24, context.hPad, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: kNavy,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                StatusChip(label: chip, color: chipColor),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              headline,
              style: TextStyle(
                color: _accent,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              explain,
              style: TextStyle(color: kNavy, fontSize: 14, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // d. HOW ASEAN COMPARES (ranking)
  // ---------------------------------------------------------------------------
  Widget _comparison(_Insights data) {
    final bool hasPerMillion = data.perMillion.isNotEmpty;
    final bool showPm = hasPerMillion && _perMillion;
    final List<_RankItem> items = showPm ? data.perMillion : data.total;
    final double maxValue = items.map((i) => i.value).fold(0.0, math.max);
    final double totalSum = data.total.fold(0.0, (s, i) => s + i.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The switch only appears when the JSON has per-million values.
        if (hasPerMillion) ...[
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Total deaths')),
                ButtonSegment(value: true, label: Text('Per million people')),
              ],
              selected: {_perMillion},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() => _perMillion = s.first),
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: kNavyFill,
                selectedForegroundColor: Colors.white,
                foregroundColor: kNavy,
                backgroundColor: kCardColor,
                side: BorderSide(color: kCardBorder),
                minimumSize: const Size.fromHeight(44),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(15),
          decoration: _cardDecoration(),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(showPm), // replay the animation when the switch changes
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, t, _) => Column(
              children: items
                  .map((i) => _rankBar(i, maxValue, t, showPm, data, totalSum))
                  .toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _rankBar(
      _RankItem item,
      double maxValue,
      double t,
      bool perMillion,
      _Insights data,
      double totalSum,
      ) {
    final bool isPh = item.country == 'Philippines';
    final String number =
    perMillion ? item.value.toStringAsFixed(2) : _fmtInt(item.value);
    final String text = item.rabiesFree
        ? '${item.hasData ? number : 'no reports'} · rabies-free'
        : number;
    final String unit =
    perMillion ? 'deaths per million people per year' : 'reported deaths';

    return _BarRow(
      label: item.country,
      labelWidth: 92,
      boldLabel: isPh,
      fraction: maxValue == 0 ? 0 : item.value / maxValue,
      progress: t,
      style: _BarStyle.solid,
      color: isPh ? _accent : _muted,
      valueText: text,
      valueMuted: item.rabiesFree,
      semanticsLabel: '${item.country}: $text $unit. Tap for details.',
      onTap: () {
        final String share = !perMillion && totalSum > 0
            ? ' That is ${(item.value / totalSum * 100).toStringAsFixed(0)}% '
            'of all reported deaths in ASEAN in these years.'
            : '';
        _showSheet(
          item.country,
          item.rabiesFree && !item.hasData ? 'No reports' : '$number $unit',
          item.rabiesFree
              ? '${item.country} is rabies-free and reported no rabies deaths '
              'in ${data.rankingYears}.'
              : 'Total for ${data.rankingYears}, from WHO data.$share',
          item.rabiesFree ? 'Rabies-free' : 'Reported',
          item.rabiesFree ? kTeal : (isPh ? kBlue : kHintGray),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // e. WHY REPORTING STRAYS MATTERS
  // ---------------------------------------------------------------------------
  Widget _whyItMatters(List<String> sentences) {
    return Column(
      children: [
        _guidelineCard(
          icon: Icons.pets,
          iconColor: _accent,
          title: 'Rabies starts with an unvaccinated dog',
          children: sentences
              .map(
                (s) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                s,
                style: TextStyle(color: kHintGray, fontSize: 12, height: 1.5),
              ),
            ),
          )
              .toList(),
        ),
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _openReportStray,
            style: ElevatedButton.styleFrom(
              backgroundColor: kBlue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.photo_camera),
            label: const Text(
              'Report a stray',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // f. NOTES + SOURCE
  // ---------------------------------------------------------------------------
  Widget _notes(_Insights data) {
    final TextStyle style = TextStyle(color: kHintGray, fontSize: 11.5, height: 1.5);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...data.notes.map(
              (n) => Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 6),
                  child: Icon(Icons.info_outline, size: 14, color: kHintGray),
                ),
                Expanded(child: Text(n, style: style)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text('Source: ${data.source}', style: style),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Shared pieces copied from the Home screen
  // ---------------------------------------------------------------------------

  // Home's safety guideline card, with any content under the title.
  Widget _guidelineCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: _cardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: kNavy,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                ...children,
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Home's empty / error message box.
  Widget _infoBox(IconData icon, String text, {VoidCallback? onRetry}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: kCardColor,
        border: Border.all(color: kCardBorder),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: kBlue, size: 35),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: kHintGray, fontSize: 14),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}

// =============================================================================
// Horizontal bar row (used by both charts)
// =============================================================================

enum _BarStyle { solid, outlined, placeholder }

/// One 44px-tall, tappable row: label, bar, and a text value after the bar.
/// The text means the bar's state never depends on color alone.
class _BarRow extends StatelessWidget {
  final String label;
  final double labelWidth;
  final bool boldLabel;
  final double fraction; // bar length as a share of the longest bar (0-1)
  final double progress; // animation progress (0-1)
  final _BarStyle style;
  final Color color;
  final String valueText;
  final bool valueMuted;
  final String semanticsLabel;
  final VoidCallback onTap;

  const _BarRow({
    required this.label,
    required this.labelWidth,
    this.boldLabel = false,
    required this.fraction,
    required this.progress,
    required this.style,
    required this.color,
    required this.valueText,
    this.valueMuted = false,
    required this.semanticsLabel,
    required this.onTap,
  });

  static const double _height = 44; // minimum tap target
  static const double _textSpace = 72; // room kept for the number after the longest bar

  /// The bar shape itself (also used by the legend).
  static Widget bar(_BarStyle style, Color color, double width) {
    const radius = BorderRadius.horizontal(right: Radius.circular(4));
    return Container(
      width: width,
      height: 16,
      decoration: switch (style) {
        _BarStyle.solid => BoxDecoration(color: color, borderRadius: radius),
        _BarStyle.outlined => BoxDecoration(
          border: Border.all(color: color, width: 1.5),
          borderRadius: radius,
        ),
        _BarStyle.placeholder => BoxDecoration(
          color: kCardBorder, // light neutral from the palette = "no data"
          borderRadius: radius,
        ),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: _height,
          child: Row(
            children: [
              SizedBox(
                width: labelWidth,
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: kNavy,
                    fontSize: 13,
                    fontWeight: boldLabel ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final double maxBar = math.max(0, box.maxWidth - _textSpace);
                    final double width = switch (style) {
                      _BarStyle.placeholder => 22 * progress,
                      // Outlined bars keep a small stub so a value of 0 stays visible.
                      _BarStyle.outlined =>
                          math.max(6, maxBar * fraction) * progress,
                      _BarStyle.solid => maxBar * fraction * progress,
                    };
                    return Row(
                      children: [
                        bar(style, color, width),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            valueText,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: valueMuted ? kHintGray : kNavy,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              fontStyle: style == _BarStyle.placeholder
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// Data classes for assets/insights.json
// =============================================================================

class _Insights {
  final String title;
  final String source;
  final String updated;
  final List<_Headline> headlines;
  final List<_Country> countries;
  final String rankingYears;
  final List<_RankItem> total;
  final List<_RankItem> perMillion; // empty when there is no population data
  final List<String> whyItMatters;
  final List<String> notes;

  _Insights.fromJson(Map<String, dynamic> j)
      : title = j['title'] as String? ?? 'Insights',
        source = j['source'] as String? ?? '',
        updated = j['updated'] as String? ?? '',
        headlines = _list(j['headlines']).map(_Headline.fromJson).toList(),
        countries = _list(j['countries']).map(_Country.fromJson).toList(),
        rankingYears = (j['ranking'] as Map?)?['years'] as String? ?? '',
        total = _list((j['ranking'] as Map?)?['total'])
            .map(_RankItem.fromJson)
            .toList(),
        perMillion = _list((j['ranking'] as Map?)?['per_million'])
            .map(_RankItem.fromJson)
            .toList(),
        whyItMatters = List<String>.from(j['why_it_matters'] as List? ?? []),
        notes = List<String>.from(j['notes'] as List? ?? []);

  _Country? countryNamed(String name) {
    for (final c in countries) {
      if (c.name == name) return c;
    }
    return null;
  }

  static List<Map<String, dynamic>> _list(Object? v) =>
      (v as List? ?? []).cast<Map<String, dynamic>>();
}

class _Headline {
  final String value;
  final String label;
  final String detail;

  _Headline.fromJson(Map<String, dynamic> j)
      : value = j['value'] as String? ?? '',
        label = j['label'] as String? ?? '',
        detail = j['detail'] as String? ?? '';
}

class _Country {
  final String name;
  final bool rabiesFree;
  final List<_YearPoint> series;

  _Country.fromJson(Map<String, dynamic> j)
      : name = j['name'] as String? ?? '',
        rabiesFree = j['rabies_free'] as bool? ?? false,
        series = (j['series'] as List? ?? [])
            .cast<Map<String, dynamic>>()
            .map(_YearPoint.fromJson)
            .toList();
}

class _YearPoint {
  final int year;
  final int? deaths; // null = not reported
  final String status; // "ok", "excluded" or "no_data"

  _YearPoint.fromJson(Map<String, dynamic> j)
      : year = (j['year'] as num).toInt(),
        deaths = (j['deaths'] as num?)?.toInt(),
        status = j['status'] as String? ?? 'ok';
}

class _RankItem {
  final String country;
  final double value;
  final bool rabiesFree;
  final bool hasData; // false = no reports at all in the ranking years

  _RankItem.fromJson(Map<String, dynamic> j)
      : country = j['country'] as String? ?? '',
        value = (j['value'] as num? ?? 0).toDouble(),
        rabiesFree = j['rabies_free'] as bool? ?? false,
        hasData = j['has_data'] as bool? ?? true;
}
