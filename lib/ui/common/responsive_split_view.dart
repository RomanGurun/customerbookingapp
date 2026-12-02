import 'package:flutter/material.dart';

/// List-and-detail layout used on iPad in both orientations.
class ResponsiveSplitView extends StatelessWidget {
  const ResponsiveSplitView({
    super.key,
    required this.list,
    required this.detail,
    this.listWidth = 380,
  });

  final Widget list;
  final Widget detail;
  final double listWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) return list;
        // iPad portrait leaves roughly 690dp next to the navigation rail.
        // Narrowing the master pane there keeps a useful detail width.
        final masterWidth = constraints.maxWidth < 900 ? 300.0 : listWidth;
        return Row(
          children: [
            SizedBox(width: masterWidth, child: list),
            const VerticalDivider(width: 1),
            Expanded(
              child: Material(
                type: MaterialType.transparency,
                child: detail,
              ),
            ),
          ],
        );
      },
    );
  }
}
