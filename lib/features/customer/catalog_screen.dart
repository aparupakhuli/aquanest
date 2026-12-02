import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/app_user.dart';
import '../../models/product.dart';
import 'cart_screen.dart';
import 'product_detail_screen.dart';

class CatalogScreen extends ConsumerStatefulWidget {
  const CatalogScreen({super.key});
  @override
  ConsumerState<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends ConsumerState<CatalogScreen> {
  String? _category; // null = all
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final user = ref.watch(appUserProvider).value;

    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Header(user: user)),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Text(
                user?.isApprovedDealer == true
                    ? 'Wholesale prices\nfor your store'
                    : 'Pure water\nfor every home',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: TextField(
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search purifiers, filters, spares…',
                ),
                onChanged: (v) => setState(() => _query = v.toLowerCase()),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                children: [
                  _CategoryChip(
                    label: 'All',
                    icon: Icons.apps,
                    selected: _category == null,
                    onTap: () => setState(() => _category = null),
                  ),
                  for (final c in categories)
                    _CategoryChip(
                      label: c,
                      icon: categoryStyle(c).icon,
                      selected: _category == c,
                      onTap: () => setState(() => _category = c),
                    ),
                ],
              ),
            ),
          ),
          ...products.when(
            loading: () => [
              const SliverFillRemaining(
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (e, _) => [
              SliverFillRemaining(
                child: EmptyState(
                  icon: Icons.cloud_off,
                  title: 'Could not load products',
                  message: '$e',
                ),
              ),
            ],
            data: (list) {
              final shown = list
                  .where((p) => _category == null || p.category == _category)
                  .where((p) => p.name.toLowerCase().contains(_query))
                  .toList();
              if (shown.isEmpty) {
                return [
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.search_off,
                      title: 'No products found',
                      message: 'Try another category or search term',
                    ),
                  ),
                ];
              }
              return [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                  sliver: SliverGrid.builder(
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          childAspectRatio: 0.66,
                          mainAxisSpacing: 18,
                          crossAxisSpacing: 14,
                        ),
                    itemCount: shown.length,
                    itemBuilder: (_, i) =>
                        ProductCard(product: shown[i], user: user),
                  ),
                ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  final AppUser? user;
  const _Header({required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = user?.name.trim() ?? '';
    final first = name.isEmpty ? 'there' : name.split(' ').first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
      child: Row(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: () => _showAccount(context, ref),
            child: InitialAvatar(name, radius: 24),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  'Hi, $first',
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
          if (user?.isApprovedDealer == true)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Pill('Dealer', color: AppColors.accent),
            ),
          const CartButton(filled: true),
        ],
      ),
    );
  }

  void _showAccount(BuildContext context, WidgetRef ref) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                user?.name ?? '',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                [
                  user?.email,
                  user?.phone,
                ].whereType<String>().where((s) => s.isNotEmpty).join('  •  '),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
                onPressed: () {
                  Navigator.pop(sheet);
                  ref.read(authServiceProvider).logout();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: ChoiceChip(
        selected: selected,
        onSelected: (_) => onTap(),
        avatar: Icon(icon, size: 18, color: fg),
        label: Text(label, style: TextStyle(color: fg)),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      ),
    );
  }
}

class ProductCard extends ConsumerWidget {
  final Product product;
  final AppUser? user;
  const ProductCard({super.key, required this.product, required this.user});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final price = product.priceFor(user);
    final outOfStock = product.stock <= 0;
    final text = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProductDetailScreen(product: product),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Hero(
              tag: 'product-${product.id}',
              child: ProductImage(
                imageUrl: product.imageUrl,
                category: product.category,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            product.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600, height: 1.25),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rupees(price),
                      style: text.titleMedium?.copyWith(fontSize: 17),
                    ),
                    if (user?.isApprovedDealer == true)
                      Text(
                        rupees(product.retailPrice),
                        style: text.bodySmall?.copyWith(
                          decoration: TextDecoration.lineThrough,
                        ),
                      )
                    else if (outOfStock)
                      Text(
                        'Out of stock',
                        style: text.bodySmall?.copyWith(
                          color: AppColors.danger,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton.filled(
                tooltip: outOfStock ? 'Out of stock' : 'Add to cart',
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.ink,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: AppColors.border,
                ),
                onPressed: outOfStock
                    ? null
                    : () {
                        ref
                            .read(cartProvider.notifier)
                            .addOrStart(product, ref.read(startQtyProvider));
                        showToast(context, '${product.name} added to cart');
                      },
                icon: const Icon(Icons.add, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
