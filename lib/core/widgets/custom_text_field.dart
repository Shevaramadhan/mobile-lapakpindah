import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class LapakTextField extends StatelessWidget {
  const LapakTextField({
    super.key,
    required this.label,
    required this.hintText,
    this.controller,
    this.prefixIcon,
    this.suffixIcon,
    this.obscureText = false,
    this.validator,
    this.trailingLabel,
    this.onTrailingTap,
    this.keyboardType,
    this.enabled = true,
    this.textInputAction,
    this.inputFormatters,
    this.maxLength,
    this.maxLines = 1,
    this.onFieldSubmitted,
    this.onChanged,
    this.autovalidateMode,
  });

  final String label;
  final String hintText;
  final TextEditingController? controller;

  final IconData? prefixIcon;
  final Widget? suffixIcon;

  final bool obscureText;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final AutovalidateMode? autovalidateMode;

  final bool enabled;

  final TextInputAction? textInputAction;

  final List<TextInputFormatter>? inputFormatters;

  final int? maxLength;

  final int maxLines;

  final ValueChanged<String>? onFieldSubmitted;

  final String? trailingLabel;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: textTheme.labelLarge),
            if (trailingLabel != null)
              GestureDetector(
                onTap: onTrailingTap,
                child: Text(
                  trailingLabel!,
                  style: textTheme.labelLarge?.copyWith(
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),

        TextFormField(
          controller: controller,
          obscureText: obscureText,
          autovalidateMode: autovalidateMode,
          validator: validator,
          keyboardType: keyboardType,
          enabled: enabled,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          maxLength: maxLength,
          maxLines: maxLines,
          onFieldSubmitted: onFieldSubmitted,
          onChanged: onChanged,
          decoration: InputDecoration(
            hintText: hintText,

            counterText: '',
            prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 18) : null,
            suffixIcon: suffixIcon,
          ),
        ),
      ],
    );
  }
}
