import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';

/// Textfeld, das das Steuerkreuz nicht festhaelt: Hoch/Runter verlassen das Feld,
/// Links/Rechts bewegen weiter den Cursor.
class DpadTextField extends StatefulWidget {
  final TextEditingController controller;
  final InputDecoration decoration;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final TextInputType? keyboardType;
  final bool autofocus;

  const DpadTextField({
    super.key,
    required this.controller,
    required this.decoration,
    this.onSubmitted,
    this.obscureText = false,
    this.keyboardType,
    this.autofocus = false,
  });

  @override
  State<DpadTextField> createState() => _DpadTextFieldState();
}

class _DpadTextFieldState extends State<DpadTextField> {
  late final FocusNode _focusNode = FocusNode(onKeyEvent: _handleKey);

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final direction = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      _ => null,
    };
    if (direction == null) return KeyEventResult.ignored;
    return node.focusInDirection(direction) ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        focusNode: _focusNode,
        controller: widget.controller,
        decoration: widget.decoration,
        onSubmitted: widget.onSubmitted,
        obscureText: widget.obscureText,
        keyboardType: widget.keyboardType,
        autofocus: widget.autofocus,
        autocorrect: !widget.obscureText && widget.keyboardType != TextInputType.url,
      );
}

/// Texteinstellung fuer die Fernbedienung (wie in Home System): sieht aus wie ein Textfeld, ist
/// aber eine Schaltflaeche mit dem aktuellen Wert. OK oeffnet [showTextInputDialog].
/// Ein echtes TextField auf der Seite faengt das Steuerkreuz ein und oeffnet gleich die Tastatur.
class PopupTextField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;
  final IconData? icon;

  /// Nach dem Uebernehmen im Dialog; [controller] hat den Wert dann schon.
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final TextInputType? keyboardType;
  final bool autofocus;

  const PopupTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.helper,
    this.icon,
    this.onSubmitted,
    this.obscureText = false,
    this.keyboardType,
    this.autofocus = false,
  });

  @override
  State<PopupTextField> createState() => _PopupTextFieldState();
}

class _PopupTextFieldState extends State<PopupTextField> {
  bool _focused = false;

  Future<void> _edit() async {
    final value = await showTextInputDialog(
      context,
      title: widget.label,
      initialValue: widget.controller.text,
      hint: widget.hint,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType,
    );
    if (value == null || !mounted) return;
    widget.controller.text = value;
    widget.onSubmitted?.call(value);
  }

  @override
  Widget build(BuildContext context) => TvFocusHighlight(
        focused: _focused,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          focusColor: Colors.transparent,
          autofocus: widget.autofocus,
          onFocusChange: (v) => setState(() => _focused = v),
          onTap: _edit,
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final text = widget.controller.text;
              return InputDecorator(
                isEmpty: text.isEmpty,
                decoration: InputDecoration(
                  labelText: widget.label,
                  helperText: widget.helper,
                  prefixIcon: widget.icon == null ? null : Icon(widget.icon),
                  suffixIcon: const Icon(Icons.edit_outlined, size: 20),
                ),
                child: Text(
                  widget.obscureText && text.isNotEmpty ? '•' * 8 : text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            },
          ),
        ),
      );
}

/// Dialog mit einem Textfeld: Return oder "Übernehmen" liefert den Text, Zurueck oder
/// "Abbrechen" null. Steuerkreuz runter fuehrt vom Feld zu den Schaltflaechen.
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  String initialValue = '',
  String? hint,
  bool obscureText = false,
  TextInputType? keyboardType,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _TextInputDialog(
        title: title,
        initialValue: initialValue,
        hint: hint,
        obscureText: obscureText,
        keyboardType: keyboardType,
      ),
    );

class _TextInputDialog extends StatefulWidget {
  final String title;
  final String initialValue;
  final String? hint;
  final bool obscureText;
  final TextInputType? keyboardType;

  const _TextInputDialog({
    required this.title,
    required this.initialValue,
    this.hint,
    this.obscureText = false,
    this.keyboardType,
  });

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final _controller = TextEditingController(text: widget.initialValue)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initialValue.length);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _accept() => Navigator.of(context).pop(_controller.text.trim());

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        // Mit Bildschirmtastatur bleibt auf dem TV wenig Hoehe.
        scrollable: true,
        content: SizedBox(
          width: 520,
          child: DpadTextField(
            controller: _controller,
            autofocus: true,
            obscureText: widget.obscureText,
            keyboardType: widget.keyboardType,
            decoration: InputDecoration(hintText: widget.hint),
            onSubmitted: (_) => _accept(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Abbrechen')),
          FilledButton(onPressed: _accept, child: const Text('Übernehmen')),
        ],
      );
}
