import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../services/admin_service.dart';
import '../models/admin_models.dart';

enum _RevenueRange { weekly, monthly, yearly }

class RevenuePoint {
  final String label;
  final double value;

  const RevenuePoint({required this.label, required this.value});
}

class RevenueChartSection extends StatefulWidget {
  final List<AdminTransaction> transactions;
  final double commissionRate;
  const RevenueChartSection({
    required this.transactions,
    required this.commissionRate,
  });

  @override
  State<RevenueChartSection> createState() => _RevenueChartSectionState();
}

class _RevenueChartSectionState extends State<RevenueChartSection> {
  _RevenueRange _selectedRange = _RevenueRange.weekly;

  static const _labels = {
    _RevenueRange.weekly: 'Weekly',
    _RevenueRange.monthly: 'Monthly',
    _RevenueRange.yearly: 'Yearly',
  };

  // Day-of-week labels starting Monday
  static const _weekdayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  double _adminRevenue(AdminTransaction transaction) {
    if (transaction.adminCommission > 0) {
      return transaction.adminCommission;
    }
    return transaction.amount * (widget.commissionRate / 100);
  }

  List<RevenuePoint> get _points {
    final now = DateTime.now();
    switch (_selectedRange) {
      case _RevenueRange.weekly:
        // Find the Monday of the current week
        final today = DateTime(now.year, now.month, now.day);
        // weekday: 1=Mon, 7=Sun
        final monday = today.subtract(Duration(days: today.weekday - 1));
        return List.generate(7, (index) {
          final day = monday.add(Duration(days: index));
          final total = widget.transactions.where((transaction) {
            final txDate = transaction.date;
            return transaction.status == 'completed' &&
                txDate.year == day.year &&
                txDate.month == day.month &&
                txDate.day == day.day;
          }).fold<double>(0, (sum, transaction) => sum + _adminRevenue(transaction));
          return RevenuePoint(
            label: _weekdayLabels[index],
            value: total,
          );
        });
      case _RevenueRange.monthly:
        return List.generate(6, (index) {
          final monthOffset = 5 - index;
          var year = now.year;
          var month = now.month - monthOffset;
          while (month <= 0) {
            month += 12;
            year -= 1;
          }
          final monthStart = DateTime(year, month, 1);
          final total = widget.transactions.where((transaction) {
            final txDate = transaction.date;
            return transaction.status == 'completed' &&
                txDate.year == monthStart.year &&
                txDate.month == monthStart.month;
          }).fold<double>(0, (sum, transaction) => sum + _adminRevenue(transaction));
          const monthLabels = [
            'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
          ];
          return RevenuePoint(
            label: monthLabels[monthStart.month - 1],
            value: total,
          );
        });
      case _RevenueRange.yearly:
        return List.generate(5, (index) {
          final year = now.year - (4 - index);
          final total = widget.transactions.where((transaction) {
            final txDate = transaction.date;
            return transaction.status == 'completed' && txDate.year == year;
          }).fold<double>(0, (sum, transaction) => sum + _adminRevenue(transaction));
          return RevenuePoint(label: year.toString(), value: total);
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final points = _points;
    final commissionLabel = widget.commissionRate.toStringAsFixed(0);
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Revenue Report',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange)),
            const SizedBox(height: 6),
            Text(
              'Admin revenue based on a $commissionLabel% commission split.',
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _RevenueRange.values.map((range) {
                final label = _labels[range] ?? '';
                return ChoiceChip(
                  label: Text(label),
                  selected: _selectedRange == range,
                  selectedColor: Colors.orange.shade100,
                  labelStyle: TextStyle(
                    color: _selectedRange == range
                        ? Colors.orange.shade900
                        : Colors.grey.shade800,
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      setState(() {
                        _selectedRange = range;
                      });
                    }
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            RevenueLineChart(points: points),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: points
                  .map((point) => Chip(
                        backgroundColor: Colors.orange.shade50,
                        label: Text(
                          '${point.label}: PHP ${point.value.toStringAsFixed(0)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class RevenueLineChart extends StatelessWidget {
  final List<RevenuePoint> points;
  const RevenueLineChart({required this.points});

  // How many Y-axis grid lines (including 0)
  static const int _yDivisions = 4;
  // Width reserved for Y-axis labels
  static const double _yLabelWidth = 48.0;

  /// Round up maxValue to a "nice" number so labels look clean
  double _niceMax(double rawMax) {
    if (rawMax <= 0) return 100.0; // default scale when no data
    final step = rawMax / _yDivisions;
    final mag = step <= 0 ? 1.0 : pow(10, (log(step) / ln10).floor()).toDouble();
    double niceStep;
    if (step / mag <= 1) niceStep = mag;
    else if (step / mag <= 2) niceStep = 2 * mag;
    else if (step / mag <= 5) niceStep = 5 * mag;
    else niceStep = 10 * mag;
    return niceStep * _yDivisions;
  }

  String _formatCurrency(double value) {
    if (value >= 1000000) return 'PHP ${(value / 1000000).toStringAsFixed(1)}M';
    if (value >= 1000) return 'PHP ${(value / 1000).toStringAsFixed(1)}k';
    return 'PHP ${value.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    final rawMax = points.isEmpty
        ? 0.0
        : points.map((p) => p.value).fold<double>(0, (a, b) => a > b ? a : b);
    final maxValue = _niceMax(rawMax);
    final allZero = rawMax == 0;

    // Build Y-axis labels: top → bottom (maxValue → 0)
    final yLabels = List.generate(_yDivisions + 1, (i) {
      final val = maxValue * (_yDivisions - i) / _yDivisions;
      return _formatCurrency(val);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Chart area with Y-axis labels on the left
        SizedBox(
          height: 160,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Y-axis labels ──
              SizedBox(
                width: _yLabelWidth,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: yLabels
                      .map((label) => Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 9,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ),
              // ── Line chart ──
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: CustomPaint(
                    painter: _RevenueLineChartPainter(
                      points,
                      maxValue,
                      allZero,
                      _yDivisions,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        // ── X-axis labels (offset by _yLabelWidth) ──
        Row(
          children: [
            SizedBox(width: _yLabelWidth),
            ...points.map((p) => Expanded(
                  child: Text(
                    p.label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 10,
                      color: Colors.grey.shade600,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )),
          ],
        ),
      ],
    );
  }
}

class _RevenueLineChartPainter extends CustomPainter {
  final List<RevenuePoint> points;
  final double maxValue;
  final bool allZero;
  final int yDivisions;

  const _RevenueLineChartPainter(
      this.points, this.maxValue, this.allZero, this.yDivisions);

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = Colors.orange;
    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.orange.withOpacity(0.15);
    final gridPaint = Paint()
      ..color = Colors.orange.shade200
      ..strokeWidth = 0.8;
    final pointPaint = Paint()
      ..style = PaintingStyle.fill
      ..color = Colors.orange.shade700;
    final pointBorderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white;

    const chartTop = 6.0;
    final chartBottom = size.height - 6.0;
    final chartHeight = chartBottom - chartTop;
    final count = points.length;
    if (count == 0) return;

    final step = count > 1 ? size.width / (count - 1) : size.width / 2;
    final yScale = maxValue > 0 ? chartHeight / maxValue : 1.0;

    // Draw horizontal grid lines aligned with Y labels
    for (var i = 0; i <= yDivisions; i++) {
      final y = chartTop + chartHeight * i / yDivisions;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Build line path
    final path = Path();
    final fillPath = Path();

    for (var i = 0; i < count; i++) {
      final value = points[i].value;
      final x = count > 1 ? step * i : size.width / 2;
      final y = allZero
          ? chartTop + chartHeight * 0.75 // sit near bottom when no data
          : chartBottom - (value * yScale).clamp(0.0, chartHeight);

      if (i == 0) {
        path.moveTo(x, y);
        fillPath.moveTo(x, chartBottom);
        fillPath.lineTo(x, y);
      } else {
        path.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }

    final lastX = count > 1 ? step * (count - 1) : size.width / 2;
    fillPath.lineTo(lastX, chartBottom);
    fillPath.close();

    canvas.drawPath(fillPath, fillPaint);
    canvas.drawPath(path, linePaint);

    // Draw dots
    for (var i = 0; i < count; i++) {
      final value = points[i].value;
      final x = count > 1 ? step * i : size.width / 2;
      final y = allZero
          ? chartTop + chartHeight * 0.75
          : chartBottom - (value * yScale).clamp(0.0, chartHeight);
      canvas.drawCircle(Offset(x, y), 5, pointPaint);
      canvas.drawCircle(Offset(x, y), 5, pointBorderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RevenueLineChartPainter old) =>
      old.points != points ||
      old.maxValue != maxValue ||
      old.allZero != allZero;
}

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: Colors.orange.shade100, height: 1),
        ),
        title: const Text(
          'Admin Dashboard',
          style: TextStyle(
            color: Colors.orange,
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: IconButton(
              icon: Icon(Icons.logout, color: Colors.orange.shade700),
              tooltip: 'Sign out',
              onPressed: () async => await FirebaseAuth.instance.signOut(),
            ),
          ),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Colors.orange,
        unselectedItemColor: Colors.grey.shade400,
        backgroundColor: Colors.white,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.verified_user),
            label: 'Verify Chefs',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.block),
            label: 'Moderate',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt),
            label: 'Transactions',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    switch (_selectedIndex) {
      case 0:
        return const _VerifyChefSection();
      case 1:
        return const _ModerateContentSection();
      case 2:
        return const _ManageTransactionsSection();
      case 3:
        return const _AdminSettingsSection();
      default:
        return const SizedBox();
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// VERIFY CHEFS SECTION
// ─────────────────────────────────────────────────────────────────────────────

class _VerifyChefSection extends StatefulWidget {
  const _VerifyChefSection();

  @override
  State<_VerifyChefSection> createState() => _VerifyChefSectionState();
}

class _VerifyChefSectionState extends State<_VerifyChefSection> {
  List<ChefApplication> _applications = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final applications = await AdminService.getPendingChefApplications();
      if (mounted) {
        setState(() {
          _applications = applications;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: Colors.orange,
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Header
          const Text(
            'Chef Applications',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.orange),
          ),
          const SizedBox(height: 8),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: CircularProgressIndicator(color: Colors.orange),
              ),
            )
          else if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Icon(Icons.error_outline, size: 48, color: Colors.orange.shade300),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to load applications',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Please check your Firestore configuration',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            )
          else if (_applications.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.orange.shade100,
                      child: const Icon(Icons.check,
                          size: 40, color: Colors.orange),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'No pending chef applications',
                      style: TextStyle(fontSize: 16, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            Text(
              '${_applications.length} pending application${_applications.length != 1 ? 's' : ''}',
              style: const TextStyle(fontSize: 16, color: Colors.black87),
            ),
            const SizedBox(height: 20),
            ..._applications.map((app) => _ChefApplicationCard(
                  app: app,
                  onActionDone: _refresh,
                )),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// CHEF APPLICATION CARD  — images viewable, confirmation dialog, auto-removes
// ─────────────────────────────────────────────────────────────────────────────

class _ChefApplicationCard extends StatefulWidget {
  final ChefApplication app;
  final VoidCallback onActionDone;

  const _ChefApplicationCard(
      {required this.app, required this.onActionDone});

  @override
  State<_ChefApplicationCard> createState() => _ChefApplicationCardState();
}

class _ChefApplicationCardState extends State<_ChefApplicationCard> {
  bool _isLoading = false;

  // ── Full-screen image viewer ──────────────────────────────────────────────
  void _viewImage(BuildContext context, String url, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _ImageViewerScreen(url: url, title: title),
      ),
    );
  }

  // ── Confirmation dialog helper ────────────────────────────────────────────
  Future<bool> _confirm({
    required BuildContext context,
    required String title,
    required String message,
    required Color confirmColor,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel',
                style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: confirmColor,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(confirmLabel,
                style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  // ── Approve ───────────────────────────────────────────────────────────────
  Future<void> _approve(BuildContext context) async {
    final confirmed = await _confirm(
      context: context,
      title: 'Approve Chef',
      message:
          'Are you sure you want to approve ${widget.app.name} as a Verified Chef? They will gain access to upload and sell premium recipes.',
      confirmColor: Colors.orange,
      confirmLabel: 'Approve',
    );
    if (!confirmed || !context.mounted) return;

    setState(() => _isLoading = true);
    try {
      await AdminService.approveChefApplication(
          widget.app.id, widget.app.uid);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(children: [
            const Icon(Icons.check_circle, color: Colors.white),
            const SizedBox(width: 10),
            Text('${widget.app.name} approved as Verified Chef!'),
          ]),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      widget.onActionDone();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Reject ────────────────────────────────────────────────────────────────
  Future<void> _reject(BuildContext context) async {
    final confirmed = await _confirm(
      context: context,
      title: 'Reject Application',
      message:
          'Are you sure you want to reject ${widget.app.name}\'s chef application? This action cannot be undone.',
      confirmColor: Colors.red,
      confirmLabel: 'Reject',
    );
    if (!confirmed || !context.mounted) return;

    setState(() => _isLoading = true);
    try {
      await AdminService.rejectChefApplication(widget.app.id);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(children: [
            const Icon(Icons.cancel, color: Colors.white),
            const SizedBox(width: 10),
            Text('${widget.app.name}\'s application rejected.'),
          ]),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      widget.onActionDone();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sampleUrls =
        List<String>.from(widget.app.sampleRecipeUrls ?? []);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Applicant header ────────────────────────────────────────
            Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.orange.shade100,
                child: Text(
                  widget.app.name.isNotEmpty
                      ? widget.app.name[0].toUpperCase()
                      : 'C',
                  style: const TextStyle(
                      fontSize: 22,
                      color: Colors.orange,
                      fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.app.name,
                        style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.orange),
                      ),
                      const SizedBox(height: 2),
                      Text(widget.app.email,
                          style: TextStyle(
                              fontSize: 13,
                              color: Colors.grey.shade600)),
                    ]),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('Pending',
                    style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
              ),
            ]),

            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),

            // ── Bio ──────────────────────────────────────────────────────
            _SectionLabel(label: 'Bio / Chef Story'),
            const SizedBox(height: 6),
            Text(widget.app.bio,
                style: const TextStyle(color: Colors.black87)),

            const SizedBox(height: 16),

            // ── Valid ID ─────────────────────────────────────────────────
            if (widget.app.validIdUrl.isNotEmpty) ...[
              _SectionLabel(label: 'Valid ID'),
              const SizedBox(height: 8),
              _TappableImagePreview(
                url: widget.app.validIdUrl,
                title: 'Valid ID — ${widget.app.name}',
                onTap: () => _viewImage(
                    context,
                    widget.app.validIdUrl,
                    'Valid ID — ${widget.app.name}'),
              ),
              const SizedBox(height: 16),
            ],

            // ── Credentials ──────────────────────────────────────────────
            if (widget.app.credentialsUrl.isNotEmpty) ...[
              _SectionLabel(label: 'Credentials / Certificate'),
              const SizedBox(height: 8),
              _TappableImagePreview(
                url: widget.app.credentialsUrl,
                title: 'Credentials — ${widget.app.name}',
                onTap: () => _viewImage(
                    context,
                    widget.app.credentialsUrl,
                    'Credentials — ${widget.app.name}'),
              ),
              const SizedBox(height: 16),
            ],

            // ── Sample recipes ───────────────────────────────────────────
            if (sampleUrls.isNotEmpty) ...[
              _SectionLabel(label: 'Sample Recipes (${sampleUrls.length})'),
              const SizedBox(height: 8),
              SizedBox(
                height: 100,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: sampleUrls.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, idx) {
                    final url = sampleUrls[idx];
                    return GestureDetector(
                      onTap: () => _viewImage(
                          context,
                          url,
                          'Sample Recipe ${idx + 1} — ${widget.app.name}'),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          children: [
                            Image.network(
                              url,
                              width: 100,
                              height: 100,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 100,
                                height: 100,
                                color: Colors.orange.shade50,
                                child: const Icon(Icons.broken_image,
                                    color: Colors.orange),
                              ),
                            ),
                            // Tap-to-view overlay hint
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 4),
                                color: Colors.black.withOpacity(0.35),
                                child: const Center(
                                  child: Icon(Icons.zoom_in,
                                      color: Colors.white, size: 16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],

            const Divider(height: 1),
            const SizedBox(height: 14),

            // ── Action buttons ───────────────────────────────────────────
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      _isLoading ? null : () => _reject(context),
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.red))
                      : const Icon(Icons.close, size: 18),
                  label: const Text('Reject'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed:
                      _isLoading ? null : () => _approve(context),
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check, size: 18),
                  label: const Text('Approve'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orange,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

// ── Small label widget ────────────────────────────────────────────────────────
class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: Colors.orange.shade700,
          letterSpacing: 0.4),
    );
  }
}

// ── Tappable image preview with zoom hint ─────────────────────────────────────
class _TappableImagePreview extends StatelessWidget {
  final String url;
  final String title;
  final VoidCallback onTap;

  const _TappableImagePreview(
      {required this.url, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            Image.network(
              url,
              height: 160,
              width: double.infinity,
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) {
                if (progress == null) return child;
                return Container(
                  height: 160,
                  color: Colors.orange.shade50,
                  child: const Center(
                      child: CircularProgressIndicator(
                          color: Colors.orange)),
                );
              },
              errorBuilder: (_, __, ___) => Container(
                height: 160,
                color: Colors.orange.shade50,
                child: const Center(
                    child: Icon(Icons.broken_image,
                        size: 48, color: Colors.orange)),
              ),
            ),
            // "Tap to view" overlay
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withOpacity(0.55),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.zoom_in, color: Colors.white, size: 18),
                    SizedBox(width: 6),
                    Text('Tap to view full image',
                        style:
                            TextStyle(color: Colors.white, fontSize: 12)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Full-screen image viewer screen ──────────────────────────────────────────
class _ImageViewerScreen extends StatelessWidget {
  final String url;
  final String title;

  const _ImageViewerScreen({required this.url, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          title,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          // Download / share hint
          IconButton(
            icon: const Icon(Icons.open_in_new, color: Colors.white),
            tooltip: 'Open full size',
            onPressed: () {},
          ),
        ],
      ),
      body: Center(
        child: InteractiveViewer(
          panEnabled: true,
          minScale: 0.5,
          maxScale: 4.0,
          child: Image.network(
            url,
            fit: BoxFit.contain,
            loadingBuilder: (_, child, progress) {
              if (progress == null) return child;
              return const Center(
                  child: CircularProgressIndicator(color: Colors.orange));
            },
            errorBuilder: (_, __, ___) => const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.broken_image, size: 64, color: Colors.grey),
                  SizedBox(height: 12),
                  Text('Could not load image',
                      style: TextStyle(color: Colors.grey)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// MODERATE CONTENT SECTION  (unchanged logic, styling refreshed)
// ─────────────────────────────────────────────────────────────────────────────

class _ModerateContentSection extends StatefulWidget {
  const _ModerateContentSection();

  @override
  State<_ModerateContentSection> createState() => _ModerateContentSectionState();
}

class _ModerateContentSectionState extends State<_ModerateContentSection> {
  List<ReportedContent> _reports = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final reports = await AdminService.getPendingReports();
      if (mounted) {
        setState(() {
          _reports = reports;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: Colors.orange,
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Moderate Content',
            style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.orange),
          ),
          const SizedBox(height: 8),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: CircularProgressIndicator(color: Colors.orange),
              ),
            )
          else if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Icon(Icons.error_outline, size: 48, color: Colors.orange.shade300),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to load reports',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Please check your Firestore configuration',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.orange,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            )
          else if (_reports.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.orange.shade100,
                      child: const Icon(Icons.check,
                          size: 40, color: Colors.orange),
                    ),
                    const SizedBox(height: 16),
                    const Text('No pending reports',
                        style: TextStyle(fontSize: 16, color: Colors.grey)),
                  ],
                ),
              ),
            )
          else
            ..._reports.map((report) => _ReportedContentCard(
                  report: report,
                  onActionDone: _refresh,
                )),
        ],
      ),
    );
  }
}

class _ReportedContentCard extends StatefulWidget {
  final ReportedContent report;
  final VoidCallback onActionDone;
  const _ReportedContentCard({required this.report, required this.onActionDone});

  @override
  State<_ReportedContentCard> createState() => _ReportedContentCardState();
}

class _ReportedContentCardState extends State<_ReportedContentCard> {
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text(widget.report.title,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  borderRadius: BorderRadius.circular(12)),
              child: Text('${widget.report.reportCount} reports',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.red.shade700)),
            ),
          ]),
          const SizedBox(height: 8),
          Text('Reason: ${widget.report.reason}',
              style: TextStyle(
                  fontSize: 14, color: Colors.grey.shade600),
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text('Type: ${widget.report.contentType}',
              style: TextStyle(
                  fontSize: 12, color: Colors.grey.shade500)),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            OutlinedButton(
              onPressed:
                  _isLoading ? null : () => _dismissReport(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.orange,
                side: const BorderSide(color: Colors.orange),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Dismiss'),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed:
                  _isLoading ? null : () => _removeContent(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Remove',
                  style: TextStyle(color: Colors.white)),
            ),
          ]),
        ]),
      ),
    );
  }

  Future<void> _removeContent(BuildContext context) async {
    setState(() => _isLoading = true);
    try {
      await AdminService.removeContent(
          widget.report.id, widget.report.contentId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Content removed successfully')));
        widget.onActionDone();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _dismissReport(BuildContext context) async {
    setState(() => _isLoading = true);
    try {
      await AdminService.dismissReport(widget.report.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Report dismissed')));
        widget.onActionDone();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// TRANSACTIONS SECTION  — real-time via StreamBuilder
// ─────────────────────────────────────────────────────────────────────────────

class _ManageTransactionsSection extends StatefulWidget {
  const _ManageTransactionsSection();

  @override
  State<_ManageTransactionsSection> createState() =>
      _ManageTransactionsSectionState();
}

class _ManageTransactionsSectionState
    extends State<_ManageTransactionsSection> {
  double _commissionRate = 15.0;

  @override
  void initState() {
    super.initState();
    _loadCommission();
  }

  Future<void> _loadCommission() async {
    try {
      final rate = await AdminService.getCommissionRate();
      if (mounted) setState(() => _commissionRate = rate);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transactions')
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
              child: CircularProgressIndicator(color: Colors.orange));
        }
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: Colors.orange.shade300),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to load transactions',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Please check your Firestore configuration',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        final transactions = docs
            .map((doc) => AdminTransaction.fromMap(
                doc.data() as Map<String, dynamic>, doc.id))
            .toList();

        // Compute stats live from the stream data
        double totalAdminRevenue = 0;
        int completedCount = 0;
        for (final t in transactions) {
          if (t.status == 'completed') {
            totalAdminRevenue += t.adminCommission > 0
                ? t.adminCommission
                : t.amount * (_commissionRate / 100);
            completedCount++;
          }
        }

        return ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Transactions',
              style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange)),
          const SizedBox(height: 20),
          Card(
            elevation: 2,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StatItem(
                      label: 'Admin Revenue',
                      value: 'PHP ${totalAdminRevenue.toStringAsFixed(2)}',
                    ),
                    _StatItem(
                      label: 'Completed',
                      value: '$completedCount',
                    ),
                  ]),
            ),
          ),
          const SizedBox(height: 20),
          RevenueChartSection(
            transactions: transactions,
            commissionRate: _commissionRate,
          ),
        ]);
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// ADMIN SETTINGS SECTION  (unchanged logic)
// ─────────────────────────────────────────────────────────────────────────────

class _AdminSettingsSection extends StatefulWidget {
  const _AdminSettingsSection();

  @override
  State<_AdminSettingsSection> createState() => _AdminSettingsSectionState();
}

class _AdminSettingsSectionState extends State<_AdminSettingsSection> {
  double _commissionRate = 15;
  bool _isLoading = true;
  bool _isSaving = false;
  Map<String, dynamic> _analytics = {};

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    setState(() => _isLoading = true);
    try {
      final commission = await AdminService.getCommissionRate();
      final analytics = await AdminService.getPlatformAnalytics();
      if (!mounted) return;
      setState(() {
        _commissionRate = commission;
        _analytics = analytics;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to load settings: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveCommission() async {
    setState(() => _isSaving = true);
    try {
      await AdminService.updateCommissionRate(_commissionRate);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Commission rate updated')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.orange));
    }

    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Settings',
          style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Colors.orange)),
      const SizedBox(height: 8),
      const Text('Adjust platform commission and review analytics.',
          style: TextStyle(color: Colors.black87)),
      const SizedBox(height: 24),
      Card(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Platform Commission',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text('${_commissionRate.toStringAsFixed(0)}%',
                style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange)),
            Slider(
              value: _commissionRate,
              min: 5,
              max: 30,
              divisions: 25,
              activeColor: Colors.orange,
              label: '${_commissionRate.toStringAsFixed(0)}%',
              onChanged: (v) => setState(() => _commissionRate = v),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveCommission,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text('Save Commission',
                        style: TextStyle(color: Colors.white)),
              ),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      const Text('Platform Analytics',
          style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.orange)),
      const SizedBox(height: 12),
      Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          _AnalyticsCard(
              title: 'Users',
              value: '${_analytics['totalUsers'] ?? 0}'),
          _AnalyticsCard(
              title: 'Chefs',
              value: '${_analytics['totalChefs'] ?? 0}'),
          _AnalyticsCard(
              title: 'Recipes',
              value: '${_analytics['totalRecipes'] ?? 0}'),
          _AnalyticsCard(
              title: 'Transactions',
              value: '${_analytics['totalTransactions'] ?? 0}'),
          _AnalyticsCard(
              title: 'Revenue',
              value:
                  'PHP ${(_analytics['totalRevenue'] ?? 0).toStringAsFixed(2)}'),
          _AnalyticsCard(
              title: 'Completed',
              value: '${_analytics['completedTransactions'] ?? 0}'),
        ],
      ),
    ]);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED SMALL WIDGETS
// ─────────────────────────────────────────────────────────────────────────────

class _AnalyticsCard extends StatelessWidget {
  final String title;
  final String value;
  const _AnalyticsCard({required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: (MediaQuery.of(context).size.width - 64) / 2,
      child: Card(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14)),
        elevation: 1,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 14, color: Colors.grey)),
                const SizedBox(height: 8),
                Text(value,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.orange)),
              ]),
        ),
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;
  const _StatItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(label,
          style:
              TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      const SizedBox(height: 8),
      Text(value,
          style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.orange)),
    ]);
  }
}
