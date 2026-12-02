import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';

class ServiceScreen extends ConsumerStatefulWidget {
  const ServiceScreen({super.key});
  @override
  ConsumerState<ServiceScreen> createState() => _ServiceScreenState();
}

class _ServiceScreenState extends ConsumerState<ServiceScreen> {
  static const _types = [
    'Installation',
    'Repair',
    'Filter change',
    'Annual maintenance',
  ];
  String _type = _types.first;
  final _desc = TextEditingController();
  DateTime? _date;
  bool _busy = false;

  Future<void> _submit() async {
    final user = ref.read(appUserProvider).value!;
    if (_desc.text.trim().isEmpty || _date == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a description and preferred date')),
      );
      return;
    }
    setState(() => _busy = true);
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
    if (mounted) {
      setState(() {
        _busy = false;
        _date = null;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Service booked')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myServiceProvider).value ?? [];
    return Scaffold(
      appBar: AppBar(title: const Text('Book a service')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            value: _type,
            decoration: const InputDecoration(
              labelText: 'Service type',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final t in _types)
                DropdownMenuItem(value: t, child: Text(t)),
            ],
            onChanged: (v) => setState(() => _type = v!),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _desc,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Describe the issue',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.calendar_today),
            label: Text(
              _date == null
                  ? 'Pick preferred date'
                  : _date.toString().substring(0, 10),
            ),
            onPressed: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.now().add(const Duration(days: 1)),
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 90)),
              );
              if (d != null) setState(() => _date = d);
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: const Text('Book service'),
          ),
          IconButton(
            icon: const Icon(Icons.build_outlined),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const ServiceScreen())),
          ),
          const SizedBox(height: 24),
          if (mine.isNotEmpty)
            Text('My requests', style: Theme.of(context).textTheme.titleMedium),
          for (final r in mine)
            Card(
              child: ListTile(
                title: Text(r.type),
                subtitle: Text(r.description),
                trailing: Chip(label: Text(r.status)),
              ),
            ),
        ],
      ),
    );
  }
}
