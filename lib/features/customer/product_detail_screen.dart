import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/providers.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../models/product.dart';
import 'cart_screen.dart';

class ProductDetailScreen extends ConsumerWidget {
  final Product product;
  const ProductDetailScreen({super.key, required this.product});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(appUserProvider).value;
    final inCart = ref.watch(
      cartProvider.select((c) => c[product.id]?.qty ?? 0),
    );
    final price = product.priceFor(user);
    final isDealer = user?.isApprovedDealer == true;
    final outOfStock = product.stock <= 0;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          children: [
            AspectRatio(
              aspectRatio: 1.05,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Hero(
                      tag: 'product-${product.id}',
                      child: ProductImage(
                        imageUrl: product.imageUrl,
                        category: product.category,
                        iconSize: 110,
                        radius: BorderRadius.circular(28),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    top: 12,
                    child: CircleIconButton(
                      icon: Icons.arrow_back,
                      tooltip: 'Back',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const Positioned(right: 12, top: 12, child: CartButton()),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.category.toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(product.name, style: text.headlineSmall),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      outOfStock
                          ? const Pill(
                              'Out of stock',
                              color: AppColors.danger,
                              icon: Icons.remove_shopping_cart_outlined,
                            )
                          : Pill(
                              '${product.stock} in stock',
                              color: AppColors.success,
                              icon: Icons.inventory_2_outlined,
                            ),
                      if (isDealer)
                        Pill(
                          'Save ${rupees(product.retailPrice - price)}',
                          color: AppColors.accent,
                          icon: Icons.sell_outlined,
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Description', style: text.titleMedium),
                  const SizedBox(height: 6),
                  Text(
                    product.description.isEmpty
                        ? 'No description available.'
                        : product.description,
                    style: text.bodySmall?.copyWith(fontSize: 14, height: 1.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rupees(price), style: text.titleLarge),
                if (isDealer)
                  Text(
                    rupees(product.retailPrice),
                    style: text.bodySmall?.copyWith(
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: FilledButton.icon(
                onPressed: outOfStock
                    ? null
                    : () {
                        ref
                            .read(cartProvider.notifier)
                            .addOrStart(product, ref.read(startQtyProvider));
                        showToast(context, 'Added to cart');
                      },
                icon: const Icon(Icons.shopping_bag_outlined),
                label: Text(
                  outOfStock
                      ? 'Out of stock'
                      : inCart > 0
                      ? 'Add another ($inCart in cart)'
                      : 'Add to cart',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
