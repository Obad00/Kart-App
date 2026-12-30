import 'package:flutter/material.dart';
import '../../core/theme/kart_type.dart';
import '../../core/theme/kart_tokens.dart';

class SkillChip extends StatelessWidget {
  final String label;
  final String? subtitle;
  final VoidCallback? onDelete;
  final Color color;

  const SkillChip({
    super.key,
    required this.label,
    this.subtitle,
    this.onDelete,
    this.color = const Color(0xFF3B82F6),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: KartType.secondary,
                  fontWeight: FontWeight.w600,
                  color: KartTokens.textColor(context, color),
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: KartType.smallest,
                    fontWeight: FontWeight.w500,
                    color: color.withValues(alpha: 0.7),
                  ),
                ),
            ],
          ),
          if (onDelete != null) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onDelete,
              child: Icon(Icons.close_rounded, size: 14, color: color),
            ),
          ],
        ],
      ),
    );
  }
}
