import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import '../constants/colors.dart';
import '../services/ad_service.dart';
import '../services/api.dart';

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  final InAppPurchase _iap = InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _sub;
  bool _isAvailable = false;
  bool _loading = true;
  List<ProductDetails> _products = [];
  String _selectedPlan = 'mira_monthly_99';

  static const Set<String> _productIds = {
    'mira_monthly_99',
    'mira_yearly_999',
    'mira_gems_50',
    'mira_gems_150',
    'mira_gems_500',
  };

  @override
  void initState() {
    super.initState();
    _initStore();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _initStore() async {
    final available = await _iap.isAvailable();
    if (!mounted) return;

    _sub = _iap.purchaseStream.listen((purchases) {
      for (final p in purchases) {
        if (p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) {
          if (p.pendingCompletePurchase) {
            _iap.completePurchase(p);
          }
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Purchase successful! ✨'),
                backgroundColor: Colors.green,
              ),
            );
            context.pop(true);
          }
        } else if (p.status == PurchaseStatus.error && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(p.error?.message ?? 'Purchase failed'),
              backgroundColor: Colors.redAccent,
            ),
          );
        }
      }
    });

    if (available) {
      final response = await _iap.queryProductDetails(_productIds);
      if (mounted) {
        setState(() {
          _isAvailable = true;
          _products = response.productDetails;
          _loading = false;
        });
      }
    } else {
      setState(() {
        _isAvailable = false;
        _loading = false;
      });
    }
  }

  Future<void> _buyProduct(String id, {bool isConsumable = false}) async {
    final match = _products.where((p) => p.id == id).toList();
    if (match.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Store products will activate once Play Console billing is connected.'),
            backgroundColor: AppColors.surfaceLight,
          ),
        );
      }
      return;
    }

    final param = PurchaseParam(productDetails: match.first);
    if (isConsumable) {
      await _iap.buyConsumable(purchaseParam: param);
    } else {
      await _iap.buyNonConsumable(purchaseParam: param);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.primary),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'M I R A  P R O',
          style: TextStyle(color: AppColors.primary, fontSize: 14, letterSpacing: 4),
        ),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Unlock Unlimited Connection 💖',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.text, fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Start your Day-1 Trial for just ₹1, plus get bonus Gems for Photos, Stories, Gifts & Live Calls.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMuted, fontSize: 13),
                  ),
                  const SizedBox(height: 24),

                  // Subscription Plans
                  _planCard(
                    id: 'mira_monthly_99',
                    title: 'Monthly Plan',
                    price: '₹1 Day-1 Trial → ₹99/mo',
                    subtitle: 'Unlimited Chat + 50 Bonus 💎/month',
                    badge: 'MOST POPULAR',
                  ),
                  const SizedBox(height: 12),
                  _planCard(
                    id: 'mira_yearly_999',
                    title: 'Yearly Plan',
                    price: '₹999/year',
                    subtitle: 'Unlimited Chat + 100 Bonus 💎/month',
                    badge: 'SAVE 16%',
                  ),
                  const SizedBox(height: 20),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => _buyProduct(_selectedPlan),
                    child: const Text(
                      'CONTINUE',
                      style: TextStyle(color: AppColors.background, fontWeight: FontWeight.bold, letterSpacing: 2),
                    ),
                  ),

                  const SizedBox(height: 32),
                  const Text(
                    'TOP UP GEMS 💎',
                    style: TextStyle(color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 2),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Expanded(child: _gemPackCard('mira_gems_50', '50 💎', '₹49')),
                      const SizedBox(width: 10),
                      Expanded(child: _gemPackCard('mira_gems_150', '150 💎', '₹129', highlight: true)),
                      const SizedBox(width: 10),
                      Expanded(child: _gemPackCard('mira_gems_500', '500 💎', '₹349')),
                    ],
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primary),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.play_circle_outline, color: AppColors.primary),
                    label: const Text(
                      'WATCH AD FOR +5 FREE 💎',
                      style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold, letterSpacing: 1),
                    ),
                    onPressed: () async {
                      final shown = await AdService.showRewardedAd(
                        onRewardEarned: () async {
                          try {
                            await ChatApi.rewardGems(5);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('+5 💎 Gems added to your account!'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          } catch (_) {}
                        },
                      );
                      if (!shown && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Ad is loading, please try again in a few seconds.'),
                            backgroundColor: AppColors.surfaceLight,
                          ),
                        );
                      }
                    },
                  ),

                  if (!_isAvailable)
                    const Padding(
                      padding: EdgeInsets.only(top: 16),
                      child: Text(
                        'Google Play Billing will connect automatically once published.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textMuted, fontSize: 11),
                      ),
                    ),
                ],
              ),
            ),
    );
  }

  Widget _planCard({
    required String id,
    required String title,
    required String price,
    required String subtitle,
    required String badge,
  }) {
    final selected = _selectedPlan == id;
    return GestureDetector(
      onTap: () => setState(() => _selectedPlan = id),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary.withValues(alpha: 0.12) : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.primary : AppColors.glassBorder, width: selected ? 2 : 1),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(title, style: const TextStyle(color: AppColors.text, fontSize: 15, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(6)),
                        child: Text(badge, style: const TextStyle(color: AppColors.background, fontSize: 9, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(price, style: const TextStyle(color: AppColors.primary, fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
                ],
              ),
            ),
            Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, color: AppColors.primary),
          ],
        ),
      ),
    );
  }

  Widget _gemPackCard(String id, String gems, String price, {bool highlight = false}) {
    return GestureDetector(
      onTap: () => _buyProduct(id, isConsumable: true),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: highlight ? AppColors.primary.withValues(alpha: 0.12) : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: highlight ? AppColors.primary : AppColors.glassBorder),
        ),
        child: Column(
          children: [
            Text(gems, style: const TextStyle(color: AppColors.text, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(price, style: const TextStyle(color: AppColors.primary, fontSize: 13, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
