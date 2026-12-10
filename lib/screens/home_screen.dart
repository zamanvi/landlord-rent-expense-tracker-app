import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../main.dart';
import '../models/models.dart';
import '../services/storage_service.dart';
import '../utils/format.dart';
import 'properties_screen.dart';
import 'property_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with RouteAware {
  List<RentPayment> _needsAttention = [];
  List<RentPayment> _recentPaid     = [];
  double _monthlyRent     = 0;
  double _monthlyExpenses = 0;
  double _toCollect       = 0;
  double _overdueTotal    = 0;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context) as PageRoute);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  @override
  void didPopNext() => _refresh();

  void _refresh() {
    setState(() {
      _needsAttention  = StorageService.getNeedsAttention();
      _monthlyRent     = StorageService.getMonthlyRentCollected();
      _monthlyExpenses = StorageService.getMonthlyExpenses();
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final monthEnd = DateTime(now.year, now.month + 1, 1);
      final unpaid = StorageService.getPayments()
          .where((p) => p.status != PaymentStatus.paid && p.balance > 0.009);
      _toCollect = unpaid
          .where((p) => p.dueDate.isBefore(monthEnd))
          .fold(0.0, (s, p) => s + p.balance);
      _overdueTotal = unpaid
          .where((p) => p.dueDate.isBefore(today))
          .fold(0.0, (s, p) => s + p.balance);
      _recentPaid      = StorageService.getPayments()
          .where((p) => p.status == PaymentStatus.paid)
          .take(5)
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = DateFormat('MMMM y').format(now);

    return Scaffold(
      backgroundColor: kBg,
      body: RefreshIndicator(
        color: kPrimary,
        onRefresh: () async => _refresh(),
        child: CustomScrollView(
          slivers: [
            // ── Teal Header ──────────────────────────────
            SliverToBoxAdapter(child: _buildHeader(month)),
            // ── Summary Cards ────────────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: _buildSummaryGrid(),
              ),
            ),
            // ── Needs Attention ──────────────────────────
            if (_needsAttention.isNotEmpty)
              SliverToBoxAdapter(
                child: _buildSection(
                  title: 'Needs Attention',
                  icon: Icons.warning_amber_rounded,
                  iconColor: const Color(0xFFDC2626),
                  child: _buildAttentionList(),
                ),
              ),
            // ── Recent Activity ───────────────────────────
            SliverToBoxAdapter(
              child: _buildSection(
                title: 'Recent Activity',
                icon: Icons.history_rounded,
                iconColor: kPrimary,
                child: _buildRecentActivity(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  // ── Header (Deep Teal) ────────────────────────
  Widget _buildHeader(String month) {
    return Container(
      color: kPrimary,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 16,
        20,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Landlord',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
              ),
              // Pro badge placeholder
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: kAmber,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  StorageService.isPro ? 'PRO' : 'FREE',
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            month,
            style: const TextStyle(
              fontFamily: 'Inter',
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }

  // ── 2×2 Summary Grid ─────────────────────────
  Widget _buildSummaryGrid() {
    final cards = [
      _SummaryCard(
        label: 'Rent Collected',
        value: money(_monthlyRent),
        icon: Icons.attach_money_rounded,
        color: kPrimary,
      ),
      _SummaryCard(
        label: 'Expenses',
        value: money(_monthlyExpenses),
        icon: Icons.receipt_outlined,
        color: const Color(0xFFDC2626),
      ),
      _SummaryCard(
        label: 'Still to Collect',
        value: money(_toCollect),
        icon: Icons.schedule_rounded,
        color: const Color(0xFF0369A1),
      ),
      _SummaryCard(
        label: 'Overdue',
        value: money(_overdueTotal),
        icon: Icons.warning_amber_rounded,
        color: _overdueTotal > 0
            ? const Color(0xFFDC2626)
            : const Color(0xFF6B7280),
      ),
    ];

    return Transform.translate(
      offset: const Offset(0, -20),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.6,
        children: cards.map(_buildSummaryCard).toList(),
      ),
    );
  }

  Widget _buildSummaryCard(_SummaryCard c) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(c.icon, color: c.color, size: 20),
              const Spacer(),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.value,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                  color: c.color,
                ),
              ),
              Text(
                c.label,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Section wrapper ───────────────────────────
  Widget _buildSection({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Widget child,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 6),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: Color(0xFF111827),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }

  // ── Needs Attention list ──────────────────────
  Widget _buildAttentionList() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    String days(int n) => n == 1 ? '1 day' : '$n days';
    return Column(
      children: _needsAttention.map((p) {
        final isOverdue = p.dueDate.isBefore(today);
        final color = isOverdue ? const Color(0xFFDC2626) : kAmber;
        final dueIn = p.dueDate.difference(today).inDays;
        final label = isOverdue
            ? 'Overdue ${days(_daysAgo(p.dueDate))}'
            : dueIn == 0
                ? 'Due today'
                : 'Due in ${days(dueIn)}';
        final prop = StorageService.getProperties()
            .where((pr) => pr.id == p.propertyId)
            .firstOrNull;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withAlpha(80)),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prop?.nickname ?? p.propertyId,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: Color(0xFF111827),
                      ),
                    ),
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    money(p.balance),
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 32,
                    child: FilledButton.tonal(
                      style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          textStyle: const TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 12,
                              fontWeight: FontWeight.w600)),
                      onPressed: () async {
                        if (await showMarkPaid(context, p) && mounted) {
                          _refresh();
                        }
                      },
                      child: const Text('Mark paid'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ── Recent Activity ───────────────────────────
  Widget _buildRecentActivity() {
    if (_recentPaid.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                StorageService.propertyCount == 0
                    ? 'No recent payments yet.\nAdd a property to get started.'
                    : 'No payments recorded yet.\nWhen you mark rent as paid, it shows here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 13,
                  color: Color(0xFF9CA3AF),
                  height: 1.6,
                ),
              ),
              if (StorageService.propertyCount == 0) ...[
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('Add Property'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => const AddPropertyScreen()),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }
    return Column(
      children: _recentPaid.map((p) {
        final prop = StorageService.getProperties()
            .where((pr) => pr.id == p.propertyId)
            .firstOrNull;
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: kPrimary.withAlpha(20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.check_circle_outline,
                    color: kPrimary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prop?.nickname ?? 'Property',
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: Color(0xFF111827),
                      ),
                    ),
                    if (p.paidDate != null)
                      Text(
                        'Paid ${DateFormat('MMM d').format(p.paidDate!)}',
                        style: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 11,
                          color: Color(0xFF6B7280),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                money(p.amount),
                style: const TextStyle(
                  fontFamily: 'Inter',
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                  color: kPrimary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  int _daysAgo(DateTime d) => DateTime.now().difference(d).inDays.abs();
}

class _SummaryCard {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _SummaryCard(
      {required this.label,
      required this.value,
      required this.icon,
      required this.color});
}
