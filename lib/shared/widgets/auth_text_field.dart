import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/kart_tokens.dart';
import '../../core/theme/kart_type.dart';
import 'touch_target.dart';

class AuthTextField extends StatefulWidget {
  final String label;
  final String? hint;
  final TextEditingController controller;
  final bool obscureText;
  final TextInputType keyboardType;
  final ValueChanged<String>? onChanged;
  final TextEditingController? matchController;
  final bool enabled;
  final IconData? prefixIcon;
  final String? errorText;

  /// Aide sous le champ, toujours visible, même avec une erreur.
  final String? helperText;
  // >1 pour un champ multi-lignes (ex: bio) — le champ garde alors sa
  // hauteur au premier rendu plutôt que de grandir avec le texte, minLines
  // reste à 1 par défaut pour ne rien changer aux champs existants.
  final int maxLines;
  final int minLines;
  // Limite de caractères (ex: bio, alignée sur le max:500 du backend) —
  // affiche un compteur "x/max" et bloque la saisie au-delà, pour ne plus
  // découvrir le dépassement seulement après un 422 à l'enregistrement.
  final int? maxLength;
  final List<TextInputFormatter>? inputFormatters;
  // Champ de recherche : croix qui efface, clavier fermé en touchant ailleurs.
  final bool clearable;

  const AuthTextField({
    super.key,
    required this.label,
    this.hint,
    required this.controller,
    this.obscureText = false,
    this.keyboardType = TextInputType.text,
    this.onChanged,
    this.matchController,
    this.enabled = true,
    this.prefixIcon,
    this.errorText,
    this.helperText,
    this.maxLines = 1,
    this.minLines = 1,
    this.maxLength,
    this.inputFormatters,
    this.clearable = false,
  });

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField>
    with SingleTickerProviderStateMixin {
  late FocusNode _focusNode;
  late bool _obscure;
  late AnimationController _animController;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _obscure = widget.obscureText;

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );

    _scaleAnim = Tween<double>(begin: 1.0, end: 1.015).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );

    _focusNode.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!mounted) return;
    setState(() {});
    if (_focusNode.hasFocus) {
      _animController.forward();
    } else {
      _animController.reverse();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isFocused = _focusNode.hasFocus;
    final hasText = widget.controller.text.isNotEmpty;
    final isMatching = widget.matchController != null &&
        hasText &&
        widget.controller.text == widget.matchController!.text;

    // Couleurs adaptatives selon le theme
    final primaryColor = colors.primary;
    final textColor = colors.onSurface;
    final hintColor = colors.onSurface.withValues(alpha: 0.65);

    final borderColor = isFocused
        ? primaryColor
        : hasText
            ? colors.onSurface.withValues(alpha: 0.3)
            : colors.onSurface.withValues(alpha: 0.12);

    final bgColor = isFocused
        ? primaryColor.withValues(alpha: isDark ? 0.08 : 0.05)
        : colors.onSurface.withValues(alpha: isDark ? 0.05 : 0.03);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: AnimatedBuilder(
        animation: _scaleAnim,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnim.value,
            child: child,
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontFamily: KartType.text,
                fontSize: isFocused || hasText ? KartType.label : KartType.body,
                color: isFocused ? (isDark ? primaryColor : KartTokens.fillBlue) : hintColor,
                fontWeight: isFocused ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: 0.5,
              ),
              child: Text(widget.label),
            ),
            const SizedBox(height: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: widget.errorText != null
                      ? Colors.red.withValues(alpha: 0.7)
                      : borderColor,
                  width: isFocused ? 1.5 : 1,
                ),
              ),
              child: TextField(
                controller: widget.controller,
                inputFormatters: widget.inputFormatters,
                focusNode: _focusNode,
                onTapOutside: widget.clearable ? (_) => _focusNode.unfocus() : null,
                obscureText: _obscure,
                keyboardType: widget.keyboardType,
                enabled: widget.enabled,
                maxLines: widget.obscureText ? 1 : widget.maxLines,
                minLines: widget.obscureText ? 1 : widget.minLines,
                maxLength: widget.maxLength,
                textCapitalization: widget.maxLines > 1
                    ? TextCapitalization.sentences
                    : TextCapitalization.none,
                onChanged: (v) {
                  setState(() {});
                  widget.onChanged?.call(v);
                },
                style: TextStyle(
                  color: textColor,
                  fontSize: KartType.body,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.3,
                ),
                cursorColor: primaryColor,
                cursorWidth: 1.5,
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: TextStyle(
                    color: hintColor,
                    fontWeight: FontWeight.w400,
                  ),
                  counterStyle: TextStyle(color: hintColor, fontSize: KartType.label),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 18,
                  ),
                  border: InputBorder.none,
                  prefixIcon: widget.prefixIcon != null
                      ? Padding(
                          padding: const EdgeInsets.only(left: 16, right: 12),
                          child: Icon(
                            widget.prefixIcon,
                            color: isFocused ? primaryColor : hintColor,
                            size: 20,
                          ),
                        )
                      : null,
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  suffixIcon: _buildSuffixIcon(isMatching, colors, isDark),
                ),
              ),
            ),
            if (widget.errorText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  widget.errorText!,
                  style: TextStyle(
                    color: KartTokens.textColor(context, KartTokens.of(context).negative),
                    fontSize: KartType.label,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            if (widget.helperText != null)
              Padding(
                padding: EdgeInsets.only(top: widget.errorText != null ? 4 : 8, left: 4),
                child: Text(widget.helperText!, style: TextStyle(color: hintColor, fontSize: KartType.label)),
              ),
          ],
        ),
      ),
    );
  }

  Widget? _buildSuffixIcon(bool isMatching, ColorScheme colors, bool isDark) {
    if (widget.clearable && widget.controller.text.isNotEmpty) {
      return IconButton(
        tooltip: 'Effacer la recherche',
        icon: Icon(Icons.close_rounded, size: 20, color: colors.onSurface.withValues(alpha: 0.5)),
        onPressed: () {
          setState(widget.controller.clear);
          widget.onChanged?.call('');
        },
      );
    }
    if (!widget.obscureText && !isMatching) return null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.matchController != null && isMatching)
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 300),
            curve: Curves.elasticOut,
            builder: (context, value, child) {
              return Transform.scale(
                scale: value,
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check,
                    color: isDark ? Colors.greenAccent : Colors.green,
                    size: 16,
                  ),
                ),
              );
            },
          ),
        if (widget.obscureText)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: TouchTarget(
              label: _obscure ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
              onTap: () => setState(() => _obscure = !_obscure),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  _obscure
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  key: ValueKey(_obscure),
                  color: colors.onSurface.withValues(alpha: 0.5),
                  size: 22,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
