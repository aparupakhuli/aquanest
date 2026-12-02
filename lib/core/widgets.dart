import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'preferences.dart';
import 'theme.dart';

/// ₹12,999 (Indian digit grouping: 1,23,456).
String rupees(num amount) {
  final s = amount.round().abs().toString();
  final sign = amount < 0 ? '-' : '';
  if (s.length <= 3) return '$sign₹$s';
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '$sign₹${groups.join(',')},$last3';
}

/// "5" for 5.0, "12.5" for 12.5.
String formatPercent(num v) =>
    v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "2 Dec 2026" (or "2 Dec 2026, 14:05" with [time]).
String formatDate(DateTime? d, {bool time = false}) {
  if (d == null) return 'Just now';
  final date = '${d.day} ${_months[d.month - 1]} ${d.year}';
  if (!time) return date;
  String two(int n) => n.toString().padLeft(2, '0');
  return '$date, ${two(d.hour)}:${two(d.minute)}';
}

/// User-facing text for an error: Firebase's message without the
/// "[plugin/code]" prefix, otherwise the error's own text.
String errorMessage(Object e) =>
    e is FirebaseException ? (e.message ?? e.code) : '$e';

void showToast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );

/// Tinted square with the product photo, or the category icon when there is none.
class ProductImage extends StatelessWidget {
  final String imageUrl, category;
  final double iconSize;
  final BorderRadius radius;
  const ProductImage({
    super.key,
    required this.imageUrl,
    required this.category,
    this.iconSize = 44,
    this.radius = const BorderRadius.all(Radius.circular(20)),
  });

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Icon(
        categoryIcon(category),
        size: iconSize,
        color: AppColors.accent,
      ),
    );
    return ClipRRect(
      borderRadius: radius,
      child: ColoredBox(
        color: context.palette.tintFor(category),
        child: imageUrl.isEmpty
            ? fallback
            : Image.network(
                imageUrl,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                errorBuilder: (_, _, _) => fallback,
              ),
      ),
    );
  }
}

/// Small tinted label, optionally with a leading icon.
class Pill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const Pill(this.label, {super.key, required this.color, this.icon});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
        ],
        // Flexible lets long labels wrap instead of overflowing narrow rows.
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Coloured pill for order / service / dealer statuses.
class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) => Pill(
    status.isEmpty ? '-' : status[0].toUpperCase() + status.substring(1),
    color: switch (status) {
      'delivered' || 'completed' || 'approved' => AppColors.success,
      'cancelled' || 'rejected' => AppColors.danger,
      'shipped' || 'scheduled' || 'confirmed' => AppColors.accent,
      _ => AppColors.warning,
    },
  );
}

/// Circle with the first letter of [name].
class InitialAvatar extends StatelessWidget {
  final String name;
  final double radius;
  const InitialAvatar(this.name, {super.key, this.radius = 20});

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: context.palette.accentSoft,
    child: Text(
      name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase(),
      style: TextStyle(
        color: AppColors.accent,
        fontWeight: FontWeight.w800,
        fontSize: radius * 0.75,
      ),
    ),
  );
}

/// Round icon button used in headers (cart, back).
class CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final int badge;
  final bool filled;
  const CircleIconButton({
    super.key,
    required this.icon,
    this.onPressed,
    this.tooltip,
    this.badge = 0,
    this.filled = false,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: filled
            ? context.palette.accentSoft
            : context.palette.card,
        foregroundColor: context.palette.ink,
        fixedSize: const Size(48, 48),
        side: filled ? null : BorderSide(color: context.palette.border),
      ),
      icon: Badge(
        isLabelVisible: badge > 0,
        backgroundColor: AppColors.accent,
        // The count pops when it changes (e.g. after "Add to cart").
        label: AnimatedSwitcher(
          duration: Motion.of(context, Motion.medium),
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: CurvedAnimation(parent: anim, curve: Curves.elasticOut),
            child: child,
          ),
          child: Text('$badge', key: ValueKey(badge)),
        ),
        child: Icon(icon),
      ),
    );
  }
}

/// Primary pill button that shows a spinner and disables itself while [busy].
class BusyButton extends StatelessWidget {
  final bool busy;
  final VoidCallback onPressed;
  final String label;
  const BusyButton({
    super.key,
    required this.busy,
    required this.onPressed,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: busy ? null : onPressed,
    child: busy
        ? SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: context.palette.onInk,
            ),
          )
        : Text(label),
  );
}

/// Sticky bar with a top hairline, for totals and primary actions.
class BottomActionBar extends StatelessWidget {
  final Widget child;
  const BottomActionBar({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
    decoration: BoxDecoration(
      color: context.palette.card,
      border: Border(top: BorderSide(color: context.palette.border)),
    ),
    child: SafeArea(top: false, child: child),
  );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final Color color;
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.color = AppColors.accent,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, size: 36, color: color),
              ),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center, style: text.titleMedium),
              if (message != null) ...[
                const SizedBox(height: 6),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(height: 1.5),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 20), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Loading / error / empty / list states for a streamed list.
class AsyncListView<T> extends StatelessWidget {
  final AsyncValue<List<T>> value;
  final IconData emptyIcon;
  final String emptyTitle;
  final String? emptyMessage;
  final Widget Function(BuildContext, T) itemBuilder;
  final double maxWidth;
  const AsyncListView({
    super.key,
    required this.value,
    required this.emptyIcon,
    required this.emptyTitle,
    this.emptyMessage,
    required this.itemBuilder,
    this.maxWidth = double.infinity,
  });

  @override
  Widget build(BuildContext context) => value.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (e, _) => EmptyState(
      icon: Icons.cloud_off,
      title: 'Could not load',
      message: errorMessage(e),
    ),
    data: (list) => list.isEmpty
        ? EmptyState(icon: emptyIcon, title: emptyTitle, message: emptyMessage)
        : Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: ListView.separated(
                padding: const EdgeInsets.all(20),
                itemCount: list.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (c, i) => itemBuilder(c, list[i]),
              ),
            ),
          ),
  );
}

/// White card with a hairline border, used for list rows and sections.
class SectionCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const SectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: context.palette.card,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: context.palette.border),
    ),
    child: child,
  );
}

/// System / Light / Dark picker. Also used from the admin menu.
class ThemeModeSelector extends ConsumerWidget {
  const ThemeModeSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return SegmentedButton<ThemeMode>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(
          value: ThemeMode.system,
          icon: Icon(Icons.brightness_auto_outlined),
          label: Text('System'),
        ),
        ButtonSegment(
          value: ThemeMode.light,
          icon: Icon(Icons.light_mode_outlined),
          label: Text('Light'),
        ),
        ButtonSegment(
          value: ThemeMode.dark,
          icon: Icon(Icons.dark_mode_outlined),
          label: Text('Dark'),
        ),
      ],
      selected: {mode},
      onSelectionChanged: (s) =>
          ref.read(themeModeProvider.notifier).set(s.first),
    );
  }
}

/// Fades and slides its child up into place when first built. [index]
/// staggers items in a list or grid (capped so long lists don't wait).
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final base = Motion.of(context, Motion.medium);
    if (base == Duration.zero) return child;
    final delay = 40 * index.clamp(0, 8);
    final total = base + Duration(milliseconds: delay);
    final start = delay / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Motion.curve),
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 16 * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
