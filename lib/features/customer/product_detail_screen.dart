import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/image_lightbox.dart';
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
    final hasPhoto = product.imageUrl.isNotEmpty;
    final heroTag = 'product-${product.id}';
    final cart = ref.read(cartProvider.notifier);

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
                    child: GestureDetector(
                      onTap: hasPhoto
                          ? () => showImageLightbox(
                              context,
                              imageUrl: product.imageUrl,
                              heroTag: heroTag,
                              caption: product.name,
                            )
                          : null,
                      child: Hero(
                        tag: heroTag,
                        child: ProductImage(
                          imageUrl: product.imageUrl,
                          category: product.category,
                          iconSize: 110,
                          radius: BorderRadius.circular(28),
                        ),
                      ),
                    ),
                  ),
                  if (hasPhoto)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.zoom_in,
                                size: 16,
                                color: Colors.white,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Tap to zoom',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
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
            FadeSlideIn(
              child: Padding(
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
                      style: text.bodySmall?.copyWith(
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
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
            // Swaps between "Add to cart" and stepper + "View cart".
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.of(context, Motion.fast),
                child: inCart > 0
                    ? Row(
                        key: const ValueKey('in-cart'),
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          QtyStepper(
                            qty: inCart,
                            step: isDealer ? 10 : 1,
                            onStep: (d) => cart.add(product, by: d),
                            onSet: (q) => cart.setQty(product, q),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: FilledButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const CartScreen(),
                                ),
                              ),
                              child: const Text(
                                'View cart',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      )
                    : SizedBox(
                        key: const ValueKey('add'),
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: outOfStock
                              ? null
                              : () => cart.addOrStart(
                                  product,
                                  ref.read(startQtyProvider),
                                ),
                          icon: const Icon(Icons.shopping_bag_outlined),
                          label: Text(
                            outOfStock ? 'Out of stock' : 'Add to cart',
                          ),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
