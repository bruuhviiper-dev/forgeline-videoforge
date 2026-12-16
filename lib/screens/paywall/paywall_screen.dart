import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../core/billing/purchase_service.dart';
import '../../core/theme/app_colors.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  bool _annualSelected = true;

  @override
  Widget build(BuildContext context) {
    final purchase = context.watch<PurchaseService>();
    final scheme = Theme.of(context).colorScheme;

    final annualProduct = purchase.products
        .where((p) => p.id == PurchaseService.productPro)
        .firstOrNull;
    final lifetimeProduct = purchase.products
        .where((p) => p.id == PurchaseService.productLifetime)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => context.pop(),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.forgeViolet,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(Icons.videocam_rounded,
                    color: Colors.white, size: 36),
              ),
              const SizedBox(height: 12),
              Text(
                'VideoForge Pro',
                style: GoogleFonts.inter(
                    fontSize: 24, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Unlock unlimited video processing',
                style: GoogleFonts.inter(
                    fontSize: 14, color: scheme.secondary),
              ),
              const SizedBox(height: 20),

              for (final b in _benefits)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: const BoxDecoration(
                          color: AppColors.forgeVioletLight,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.check_rounded,
                            color: AppColors.forgeVioletDark, size: 14),
                      ),
                      const SizedBox(width: 10),
                      Text(b,
                          style: GoogleFonts.inter(
                              fontSize: 14, fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),

              const SizedBox(height: 20),

              GestureDetector(
                onTap: () => setState(() => _annualSelected = true),
                child: _PlanTile(
                  selected: _annualSelected,
                  badge: 'BEST VALUE',
                  title: 'Annual',
                  price: annualProduct?.price ?? '—',
                  sub: '7-day free trial',
                ),
              ),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => setState(() => _annualSelected = false),
                child: _PlanTile(
                  selected: !_annualSelected,
                  title: 'Lifetime',
                  price: lifetimeProduct?.price ?? '—',
                  sub: 'One-time purchase',
                ),
              ),

              const Spacer(),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () {
                    final product =
                        _annualSelected ? annualProduct : lifetimeProduct;
                    if (product != null) purchase.purchase(product);
                  },
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.forgeViolet),
                  child: Text(
                    _annualSelected ? 'Start Free Trial' : 'Buy Lifetime',
                    style: GoogleFonts.inter(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => purchase.restore(),
                child: Text('Restore purchases',
                    style: TextStyle(
                        color: scheme.secondary, fontSize: 12)),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Subscriptions auto-renew unless cancelled 24h before renewal. Manage in Google Play.',
                  style: GoogleFonts.inter(
                      fontSize: 10, color: scheme.secondary),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const _benefits = [
    'Unlimited exports per day',
    'No file size limit',
    'Trim & Speed control',
    'All formats — MP4, WebM, MKV, MP3, AAC',
    'Audio extraction & removal',
  ];
}

class _PlanTile extends StatelessWidget {
  final bool selected;
  final String? badge;
  final String title;
  final String price;
  final String sub;

  const _PlanTile({
    required this.selected,
    this.badge,
    required this.title,
    required this.price,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selected ? AppColors.forgeViolet : scheme.outlineVariant,
          width: selected ? 2 : 1,
        ),
        color: selected ? AppColors.forgeVioletLight : scheme.surface,
      ),
      child: Row(
        children: [
          Icon(
            selected
                ? Icons.radio_button_checked_rounded
                : Icons.radio_button_unchecked_rounded,
            color: selected ? AppColors.forgeViolet : null,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Text(title,
                      style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700, fontSize: 15)),
                  if (badge != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.forgeViolet,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(badge!,
                          style: GoogleFonts.inter(
                              fontSize: 10,
                              color: Colors.white,
                              fontWeight: FontWeight.w700)),
                    ),
                  ],
                ]),
                Text(sub,
                    style: GoogleFonts.inter(
                        fontSize: 12,
                        color: AppColors.forgeVioletDark)),
              ],
            ),
          ),
          Text(price,
              style: GoogleFonts.inter(
                  fontWeight: FontWeight.w700, fontSize: 16)),
        ],
      ),
    );
  }
}
