import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

class ServiceScreen extends ConsumerStatefulWidget {
  const ServiceScreen({super.key});
  @override
  ConsumerState<ServiceScreen> createState() => _ServiceScreenState();
}

class _ServiceScreenState extends ConsumerState<ServiceScreen> {
  static const _types = {
    'Installation': Icons.home_repair_service_outlined,
    'Repair': Icons.build_outlined,
    'Filter change': Icons.filter_alt_outlined,
    'Annual maintenance': Icons.event_repeat_outlined,
  };
  String _type = _types.keys.first;
  final _desc = TextEditingController();
  DateTime? _date;
  bool _busy = false;

  @override
  void dispose() {
    _desc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final user = ref.read(appUserProvider).value;
    if (user == null) return;
    if (_desc.text.trim().isEmpty || _date == null) {
      return showToast(context, 'Add a description and preferred date');
    }
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance.collection('serviceRequests').add({
        'userId': user.uid,
        'userName': user.name,
        'phone': user.phone,
        'type': _type,
        'description': _desc.text.trim(),
        'preferredDate': Timestamp.fromDate(_date!),
        'status': 'open',
        'createdAt': FieldValue.serverTimestamp(),
      });
      _desc.clear();
      _date = null;
      if (mounted) showToast(context, 'Service booked');
    } catch (e) {
      if (mounted) {
        showToast(context, 'Could not book service: ${errorMessage(e)}');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
    );
    if (d != null) setState(() => _date = d);
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myServiceProvider).value ?? [];
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Book a service')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('What do you need?', style: text.titleMedium),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.3,
            children: [
              for (final MapEntry(key: t, value: icon) in _types.entries)
                _TypeTile(
                  label: t,
                  icon: icon,
                  selected: _type == t,
                  onTap: () => setState(() => _type = t),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Describe the issue', style: text.titleMedium),
          const SizedBox(height: 10),
          TextField(
            controller: _desc,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'e.g. Water tastes salty, purifier makes noise…',
            ),
          ),
          const SizedBox(height: 20),
          Text('Preferred date', style: text.titleMedium),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _pickDate,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: context.palette.surface,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_today_outlined, size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _date == null ? 'Pick a date' : formatDate(_date),
                      style: TextStyle(
                        color: _date == null
                            ? context.palette.inkMuted
                            : context.palette.ink,
                      ),
                    ),
                  ),
                  Icon(Icons.chevron_right, color: context.palette.inkMuted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          BusyButton(busy: _busy, onPressed: _submit, label: 'Book service'),
          if (mine.isNotEmpty) ...[
            const SizedBox(height: 32),
            Text('My requests', style: text.titleMedium),
            const SizedBox(height: 10),
            for (final r in mine)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SectionCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: context.palette.accentSoft,
                        child: Icon(
                          _types[r.type] ?? Icons.build_outlined,
                          color: AppColors.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.type,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${formatDate(r.preferredDate)} · ${r.description}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: text.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusChip(r.status),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _TypeTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _TypeTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? context.palette.onInk : context.palette.ink;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? context.palette.ink : context.palette.surface,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: fg, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
