import 'package:flutter/material.dart';

class ActivityRecommendationWidget extends StatelessWidget {
  final double anxiety;
  final String recommendation;
  final double threshold;

  const ActivityRecommendationWidget({
    super.key,
    required this.anxiety,
    required this.recommendation,
    required this.threshold,
  });

  @override
  Widget build(BuildContext context) {
    final isHigh = anxiety > threshold;
    final color = isHigh ? Colors.orange : Colors.green;
    final icon = isHigh ? Icons.book_outlined : Icons.play_circle_outline;
    final label = isHigh ? '焦虑偏高，建议放松' : '状态良好，可以学习';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(fontSize: 12, color: color)),
                const SizedBox(height: 2),
                Text(recommendation,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
