import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';

const _orderStatuses = [
  'placed',
  'confirmed',
  'shipped',
  'delivered',
  'cancelled',
];
const _serviceStatuses = ['open', 'scheduled', 'completed', 'cancelled'];

class AdminScreen extends ConsumerWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('AquaStore Admin'),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () => ref.read(authServiceProvider).logout(),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.receipt_long), text: 'Orders'),
              Tab(icon: Icon(Icons.store), text: 'Dealers'),
              Tab(icon: Icon(Icons.build), text: 'Service desk'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_OrdersTab(), _DealersTab(), _ServiceTab()],
        ),
      ),
    );
  }
}

Widget _centered(Widget child) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 900),
    child: child,
  ),
);

class _OrdersTab extends ConsumerWidget {
  const _OrdersTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(allOrdersProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (list) => list.isEmpty
              ? const Center(child: Text('No orders yet'))
              : _centered(
                  ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final o = list[i];
                      return Card(
                        child: ExpansionTile(
                          title: Text(
                            '₹${o.total}  •  ${o.userName.isEmpty ? o.userEmail : o.userName}'
                            '${o.role == 'dealer' ? '  (Dealer)' : ''}',
                          ),
                          subtitle: Text(
                            '${o.createdAt?.toString().substring(0, 16) ?? 'just now'}  •  ${o.paymentMethod.toUpperCase()}',
                          ),
                          trailing: DropdownButton<String>(
                            value: _orderStatuses.contains(o.status)
                                ? o.status
                                : 'placed',
                            underline: const SizedBox(),
                            items: [
                              for (final s in _orderStatuses)
                                DropdownMenuItem(value: s, child: Text(s)),
                            ],
                            onChanged: (v) => FirebaseFirestore.instance
                                .collection('orders')
                                .doc(o.id)
                                .update({'status': v}),
                          ),
                          children: [
                            for (final it in o.items)
                              ListTile(
                                dense: true,
                                title: Text('${it['name']} × ${it['qty']}'),
                                trailing: Text(
                                  '₹${it['unitPrice'] * it['qty']}',
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Email: ${o.userEmail}\nDeliver to: ${o.address}',
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
        );
  }
}

class _DealersTab extends ConsumerWidget {
  const _DealersTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(dealersProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (list) => list.isEmpty
              ? const Center(child: Text('No dealer registrations'))
              : _centered(
                  ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final d = list[i];
                      void set(String s) => FirebaseFirestore.instance
                          .collection('users')
                          .doc(d.uid)
                          .update({'dealerStatus': s});
                      return Card(
                        child: ListTile(
                          title: Text(d.name),
                          subtitle: Text('${d.email}\n${d.phone}'),
                          isThreeLine: true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Chip(label: Text(d.dealerStatus)),
                              if (d.dealerStatus != 'approved')
                                IconButton(
                                  tooltip: 'Approve',
                                  icon: const Icon(
                                    Icons.check_circle,
                                    color: Colors.green,
                                  ),
                                  onPressed: () => set('approved'),
                                ),
                              if (d.dealerStatus != 'rejected')
                                IconButton(
                                  tooltip: 'Reject',
                                  icon: const Icon(
                                    Icons.cancel,
                                    color: Colors.red,
                                  ),
                                  onPressed: () => set('rejected'),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
        );
  }
}

class _ServiceTab extends ConsumerWidget {
  const _ServiceTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(allServiceProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (list) => list.isEmpty
              ? const Center(child: Text('No service requests'))
              : _centered(
                  ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final r = list[i];
                      return Card(
                        child: ListTile(
                          title: Text('${r.type} • ${r.userName}'),
                          subtitle: Text(
                            '${r.description}\nPhone: ${r.phone}\nPreferred: ${r.preferredDate?.toString().substring(0, 10) ?? '-'}',
                          ),
                          isThreeLine: true,
                          trailing: DropdownButton<String>(
                            value: _serviceStatuses.contains(r.status)
                                ? r.status
                                : 'open',
                            underline: const SizedBox(),
                            items: [
                              for (final s in _serviceStatuses)
                                DropdownMenuItem(value: s, child: Text(s)),
                            ],
                            onChanged: (v) => FirebaseFirestore.instance
                                .collection('serviceRequests')
                                .doc(r.id)
                                .update({'status': v}),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        );
  }
}
