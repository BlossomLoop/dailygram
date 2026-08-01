import 'package:flutter/material.dart';

class HabitStatusSection extends StatelessWidget {
  const HabitStatusSection({
    required this.title,
    required this.children,
    required this.initiallyExpanded,
    this.sectionKey,
    super.key,
  });

  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;
  final Key? sectionKey;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      key: sectionKey,
      initiallyExpanded: initiallyExpanded,
      maintainState: true,
      title: Text(title, style: Theme.of(context).textTheme.titleMedium),
      children: children,
    );
  }
}
