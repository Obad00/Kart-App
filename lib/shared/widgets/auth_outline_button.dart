import 'package:flutter/material.dart';
import '../../core/theme/kart_type.dart';
import '../../core/theme/kart_buttons.dart';

class AuthOutlineButton extends StatefulWidget {
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool expanded;
  final bool loading;

  /// Couleur du texte et du contour. Blanc par défaut (écrans toujours
  /// sombres) ; à donner sur un écran qui suit le thème de l'app.
  final Color foreground;

  const AuthOutlineButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.expanded = true,
    this.loading = false,
    this.foreground = Colors.white,
  });

  @override
  State<AuthOutlineButton> createState() => _AuthOutlineButtonState();
}

class _AuthOutlineButtonState extends State<AuthOutlineButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );

    _scaleAnim = Tween<double>(begin: 1.0, end: 0.97).animate(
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
      setState(() => _isHovered = true);
      _controller.forward();
    }
  }

  void _handleTapUp(TapUpDetails details) {
    setState(() => _isHovered = false);
    _controller.reverse();
  }

  void _handleTapCancel() {
    setState(() => _isHovered = false);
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
            // 12 (et non 24) : dans un Expanded étroit (ex: "Retour" à côté
            // de "Continuer" sur l'inscription), 24 de chaque côté ne
            // laissait que ~55 px pour l'icône et le texte, coupé en "Ret…".
            horizontal: widget.expanded ? 12 : 32,
          ),
          decoration: BoxDecoration(
            color: _isHovered
                ? widget.foreground.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: KartButtons.borderRadius,
            border: Border.all(
              color: isEnabled
                  ? widget.foreground.withValues(alpha: _isHovered ? 0.5 : 0.25)
                  : Colors.grey[700]!,
              width: 1,
            ),
          ),
          child: Center(
            child: widget.loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white54,
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (widget.icon != null) ...[
                        Icon(
                          widget.icon,
                          color: isEnabled ? widget.foreground.withValues(alpha: 0.7) : Colors.grey[600],
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                      ],
                      // Se réduit légèrement plutôt que d'être coupé.
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            widget.label,
                            maxLines: 1,
                            style: TextStyle(
                              color:
                                  isEnabled ? widget.foreground : Colors.grey[600],
                              fontWeight: FontWeight.w600,
                              fontSize: KartType.body,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
