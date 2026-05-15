import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/theme/design_system.dart';
import '../../domain/entities/transaction_entity.dart';
import '../../domain/repositories/i_transaction_repository.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = RepositoryProvider.of<ITransactionRepository>(context);

    return Scaffold(
      backgroundColor: DesignSystem.background,
      appBar: AppBar(
        backgroundColor: DesignSystem.emeraldGreen,
        title: const Text(
          'Profile',
          style: TextStyle(
            color: DesignSystem.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        elevation: 0,
      ),
      body: StreamBuilder<List<TransactionEntity>>(
        stream: repository.watchTransactions(),
        builder: (context, snapshot) {
          final transactions = snapshot.data ?? const <TransactionEntity>[];
          final score = _trustScoreFromTransactions(transactions);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              GlassContainer(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Trust Score',
                      style: DesignSystem.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Based on paid vs unpaid history',
                      style: DesignSystem.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: RepaintBoundary(
                        child: _TrustGauge(score: score),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  int _trustScoreFromTransactions(List<TransactionEntity> transactions) {
    if (transactions.isEmpty) return 0;
    final paid = transactions.where((t) => t.isPaid).length;
    final pct = (paid / transactions.length) * 100.0;
    return pct.isFinite ? pct.round().clamp(0, 100) : 0;
  }
}

class _TrustGauge extends StatelessWidget {
  final int score;

  const _TrustGauge({required this.score});

  @override
  Widget build(BuildContext context) {
    final value = (score / 100.0).clamp(0.0, 1.0);
    final ringColor = Color.lerp(Colors.red, Colors.green, value) ?? Colors.green;

    return SizedBox(
      width: 160,
      height: 160,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 160,
            height: 160,
            child: CircularProgressIndicator(
              value: value,
              strokeWidth: 12,
              backgroundColor: DesignSystem.textLight.withOpacity(0.15),
              valueColor: AlwaysStoppedAnimation<Color>(ringColor),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$score',
                style: DesignSystem.textTheme.displayLarge?.copyWith(
                  fontSize: 40,
                  fontWeight: FontWeight.w900,
                ),
              ),
              Text(
                '/ 100',
                style: DesignSystem.textTheme.bodyMedium?.copyWith(
                  color: DesignSystem.textLight,
                ),
              ),
            ],
          ),
          Positioned(
            bottom: 20,
            child: Transform.rotate(
              angle: (value * 2 * math.pi) - (math.pi / 2),
              child: Icon(
                Icons.navigation,
                size: 18,
                color: ringColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

