import 'package:flutter/material.dart';

/// A compact selector whose open menu shares the trigger's visible bounds.
class ChoiceMenu<T> extends StatelessWidget {
  const ChoiceMenu(
      {super.key,
      required this.value,
      required this.options,
      required this.onChanged,
      required this.width,
      required this.label,
      this.icon});

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final double width;
  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final actual = constraints.constrainWidth(width);
      return SizedBox(
          width: actual,
          child: MenuAnchor(
            style: MenuStyle(
              alignment: AlignmentDirectional.bottomStart,
              minimumSize: WidgetStatePropertyAll(Size(actual, 0)),
              maximumSize: WidgetStatePropertyAll(Size(actual, 320)),
              padding: const WidgetStatePropertyAll(
                  EdgeInsets.symmetric(vertical: 4)),
            ),
            menuChildren: [
              for (final option in options.entries)
                SizedBox(
                    width: actual,
                    child: MenuItemButton(
                      onPressed: () => onChanged(option.key),
                      child: Text(option.value,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    )),
            ],
            builder: (context, controller, _) => Tooltip(
                message: label,
                child: OutlinedButton(
                  onPressed: () => controller.isOpen
                      ? controller.close()
                      : controller.open(),
                  style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8)),
                  child: Row(children: [
                    if (icon != null) ...[
                      Icon(icon, size: 15),
                      const SizedBox(width: 5)
                    ],
                    Expanded(
                        child: Text(options[value] ?? label,
                            overflow: TextOverflow.ellipsis, maxLines: 1)),
                    const Icon(Icons.expand_more, size: 16),
                  ]),
                )),
          ));
    });
  }
}
