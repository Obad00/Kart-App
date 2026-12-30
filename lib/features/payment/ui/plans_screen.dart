import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/payment_provider.dart';
import '../models/plan.dart';
import '../../../core/theme/kart_type.dart';

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key});

  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PaymentProvider>().loadPlans();
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PaymentProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0A),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        // Fond de cet écran toujours sombre (pas adaptatif au thème).
        systemOverlayStyle: SystemUiOverlayStyle.light,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Choisir un plan',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: _buildBody(provider),
      bottomNavigationBar: provider.selectedPlan != null
          ? _buildBottomButton()
          : null,
    );
  }

  Widget _buildBody(PaymentProvider provider) {
    if (provider.state == PaymentState.loading && provider.plans.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (provider.state == PaymentState.error && provider.plans.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, color: Colors.red[300], size: 48),
            const SizedBox(height: 16),
            Text(
              provider.error ?? 'Une erreur est survenue',
              style: TextStyle(color: Colors.grey[400]),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => provider.loadPlans(),
              child: const Text('Réessayer'),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Passez au niveau supérieur',
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: KartType.body,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        ...provider.plans.map((plan) => _buildPlanCard(plan, provider)),
      ],
    );
  }

  Widget _buildPlanCard(Plan plan, PaymentProvider provider) {
    final isSelected = provider.selectedPlan?.id == plan.id;
    final isPro = plan.slug == 'pro';

    return GestureDetector(
      onTap: () => provider.selectPlan(plan),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: isSelected
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.white.withValues(alpha: 0.03),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? (isPro ? Colors.amber : Colors.white.withValues(alpha: 0.3))
                : Colors.white.withValues(alpha: 0.08),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (isPro)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Colors.amber, Colors.orange],
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'POPULAIRE',
                      style: TextStyle(
                        color: Colors.black,
                        fontSize: KartType.smallest,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const Spacer(),
                if (isSelected)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isPro ? Colors.amber : Colors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.check,
                      size: 14,
                      color: isPro ? Colors.black : const Color(0xFF0A0A0A),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              plan.name,
              style: const TextStyle(
                fontFamily: KartType.titles,
                color: Colors.white,
                fontSize: KartType.tabTitle,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  plan.formattedPrice,
                  style: TextStyle(
                    fontFamily: KartType.titles,
                    color: isPro ? Colors.amber : Colors.white,
                    fontSize: KartType.tabTitle,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (!plan.isFree)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4, left: 4),
                    child: Text(
                      plan.billingCycleLabel,
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: KartType.body,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              plan.description,
              style: TextStyle(
                color: Colors.grey[400],
                fontSize: KartType.body,
              ),
            ),
            const SizedBox(height: 20),
            ...plan.features.map((feature) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: isPro ? Colors.amber : Colors.green,
                        size: 18,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          feature,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: KartType.body,
                          ),
                        ),
                      ),
                    ],
                  ),
                )),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomButton() {
    final provider = context.watch<PaymentProvider>();

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: provider.selectedPlan!.isFree
                ? null
                : () => Navigator.pushNamed(context, '/payment/methods'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              provider.selectedPlan!.isFree
                  ? 'Plan actuel'
                  : 'Continuer',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: KartType.body,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
