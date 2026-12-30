import 'package:flutter/material.dart';
import '../../core/theme/kart_type.dart';
import '../../core/theme/kart_buttons.dart';

class AuthPrimaryButton extends StatefulWidget {
  final String label;
  final bool loading;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool expanded;

  const AuthPrimaryButton({
    super.key,
    required this.label,
    this.loading = false,
    this.onTap,
    this.icon,
    this.expanded = true,
  });

  @override
  State<AuthPrimaryButton> createState() => _AuthPrimaryButtonState();
}

class _AuthPrimaryButtonState extends State<AuthPrimaryButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    _scaleAnim = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTapDown(TapDownDetails details) {
    if (widget.onTap != null && !widget.loading) {
      _controller.forward();
    }
  }

  void _handleTapUp(TapUpDetails details) {
    _controller.reverse();
  }

  void _handleTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.onTap != null && !widget.loading;

    return AnimatedBuilder(
      animation: _scaleAnim,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnim.value,
          child: child,
        );
      },
      child: GestureDetector(
        onTapDown: _handleTapDown,
        onTapUp: _handleTapUp,
        onTapCancel: _handleTapCancel,
        onTap: isEnabled ? widget.onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: widget.expanded ? double.infinity : null,
          constraints: BoxConstraints(
            minWidth: widget.expanded ? double.infinity : 200,
          ),
          height: KartButtons.heightOf(context),
          padding: EdgeInsets.symmetric(
            horizontal: widget.expanded ? 24 : 32,
          ),
          decoration: BoxDecoration(
            color: isEnabled ? Colors.white : Colors.grey[800],
            // Blanc sur fond clair : un contour fin le garde visible.
            border: isEnabled && Theme.of(context).brightness == Brightness.light ? Border.all(color: const Color(0xFFC9CED6)) : null,
            borderRadius: KartButtons.borderRadius,
          ),
          child: Center(
            child: widget.loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: isEnabled ? Colors.black : Colors.grey[600],
                    ),
                  )
                // Libellé jamais coupé : si le bouton est trop étroit (bouton
                // à côté de « Retour » sur un petit écran), icône et texte
                // rétrécissent ensemble. Sinon, taille normale.
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.icon != null) ...[
                          Icon(
                            widget.icon,
                            color: isEnabled ? Colors.black : Colors.grey[500],
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                        ],
                        Text(
                          widget.label,
                          maxLines: 1,
                          style: TextStyle(
                            color: isEnabled ? Colors.black : Colors.grey[500],
                            fontWeight: FontWeight.w600,
                            fontSize: KartType.body,
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
