import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';

class OrdersScreen extends ConsumerWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orders = ref.watch(myOrdersProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My orders')),
      body: orders.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (list) => list.isEmpty
            ? const Center(child: Text('No orders yet'))
            : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final o = list[i];
                  return Card(
                    child: ExpansionTile(
                      title: Text('₹${o.total}  •  ${o.items.length} item(s)'),
                      subtitle: Text(
                        '${o.createdAt?.toString().substring(0, 16) ?? 'just now'}  •  ${o.paymentMethod.toUpperCase()}',
                      ),
                      trailing: Chip(label: Text(o.status)),
                      children: [
                        for (final it in o.items)
                          ListTile(
                            dense: true,
                            title: Text('${it['name']} × ${it['qty']}'),
                            trailing: Text('₹${it['unitPrice'] * it['qty']}'),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text('Deliver to: ${o.address}'),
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
