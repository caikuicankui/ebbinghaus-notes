import 'package:material_ui/material_ui.dart';

/// 将同一类设置或操作收在一个圆角分组里。
class InsetGroup extends StatelessWidget {
  const InsetGroup({
    super.key,
    required this.children,
    this.padding = EdgeInsets.zero,
    this.spacing = 0,
    this.dividers = false,
  });
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double spacing;
  final bool dividers;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, item) in children.indexed) ...[
            if (i > 0 && dividers) const Divider(indent: 16),
            if (i > 0 && spacing > 0) SizedBox(height: spacing),
            item,
          ],
        ],
      ),
    ),
  );
}
