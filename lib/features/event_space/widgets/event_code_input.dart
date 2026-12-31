import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/kart_tokens.dart';
import '../utils/event_space_logic.dart';
import '../../../core/theme/kart_type.dart';

/// « Code de l'événement » : 6 cases, clavier numérique, collage accepté
/// (espaces ou tirets retirés), erreur affichée sous le champ.
class EventCodeInput extends StatefulWidget {
  final ValueChanged<String> onCompleted;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final bool enabled;
  final TextEditingController? controller;

  const EventCodeInput({
    super.key,
    required this.onCompleted,
    this.onChanged,
    this.errorText,
    this.enabled = true,
    this.controller,
  });

  @override
  State<EventCodeInput> createState() => _EventCodeInputState();
}

class _EventCodeInputState extends State<EventCodeInput> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onText);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _focus.requestFocus();
    });
  }

  void _onText() {
    final clean = sanitizeEventCode(_controller.text);
    if (clean != _controller.text) {
      _controller.value = TextEditingValue(text: clean, selection: TextSelection.collapsed(offset: clean.length));
      return;
    }
    setState(() {});
    widget.onChanged?.call(clean);
    if (isCompleteEventCode(clean)) widget.onCompleted(clean);
  }

  @override
  void dispose() {
    _controller.removeListener(_onText);
    if (widget.controller == null) _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = KartTokens.of(context);
    final code = _controller.text;
    final hasError = widget.errorText != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: "Code de l'événement, 6 chiffres",
          textField: true,
          child: GestureDetector(
            onTap: () => _focus.requestFocus(),
            child: Stack(
              children: [
                // Champ réel, invisible : clavier, collage, lecteur d'écran.
                Opacity(
                  opacity: 0,
                  child: SizedBox(height: 56, child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    enabled: widget.enabled,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 \-]'))],
                    showCursor: false,
                    enableInteractiveSelection: true,
                  )),
                ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: Row(
                      children: List.generate(6, (i) {
                        final filled = i < code.length;
                        final active = _focus.hasFocus && i == code.length.clamp(0, 5);
                        return Expanded(
                          child: Container(
                            margin: EdgeInsets.only(right: i < 5 ? 8 : 0),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Theme.of(context).brightness == Brightness.dark ? tokens.pageBackground : tokens.sheetBackground,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                width: active ? 2 : 1,
                                color: hasError ? tokens.negative : (active ? tokens.activeBlue : tokens.softBorder),
                              ),
                            ),
                            child: Text(
                              filled ? code[i] : '',
                              style: TextStyle(fontSize: KartType.tabTitle, fontWeight: FontWeight.w600, color: tokens.textPrimary),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 8),
          Text(widget.errorText!, style: TextStyle(color: tokens.negative, fontSize: KartType.secondary, fontWeight: FontWeight.w600)),
        ],
      ],
    );
  }
}
