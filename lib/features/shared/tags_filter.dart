import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../../core/theme/app_tokens.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/filters.dart';
import '../../domain/entities/entities.dart';

/// All tags behind one entry in a row of filters, however many there are.
/// The menu stays open while tags are ticked.
class TagsFilter extends StatelessWidget {
  const TagsFilter({
    super.key,
    required this.tags,
    required this.selected,
    required this.countOf,
    required this.onToggle,
    required this.onClear,
  });
  final List<Tag> tags;
  final Set<String> selected;

  /// How many items there would be with this tag as well.
  final int Function(String tagId) countOf;
  final void Function(String tagId) onToggle;
  final VoidCallback onClear;

  String get _label {
    final on = tags.where((t) => selected.contains(t.id)).toList();
    return switch (on.length) {
      0 => 'tags'.tr,
      1 => tagLabel(on.first.name),
      _ => '${tagLabel(on.first.name)} +${on.length - 1}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final one = tags.where((t) => selected.contains(t.id)).firstOrNull;
    final height = MediaQuery.sizeOf(context).height;
    return MenuAnchor(
      crossAxisUnconstrained: false,
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(t.raised),
        maximumSize: WidgetStatePropertyAll(Size(300, height * 0.5)),
        minimumSize: const WidgetStatePropertyAll(Size(220, 0)),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.md))),
      ),
      menuChildren: [
        for (final tag in tags)
          CheckboxMenuButton(
            value: selected.contains(tag.id),
            closeOnActivate: false,
            onChanged: (_) => onToggle(tag.id),
            trailingIcon: Text('${countOf(tag.id)}', style: context.text.labelMedium?.copyWith(color: t.inkSoft)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilterDot(Color(tag.color)),
                const SizedBox(width: Gap.sm),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Text(tagLabel(tag.name), overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        if (selected.isNotEmpty)
          MenuItemButton(
            leadingIcon: const Icon(Icons.close_rounded, size: 18),
            onPressed: onClear,
            child: Text('tags_clear'.tr),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        expanded: menu.isOpen,
        child: FilterPill(
          label: _label,
          icon: one == null ? Icons.sell_outlined : null,
          dot: one == null ? null : Color(one.color),
          selected: one != null,
          // With tags chosen: what they leave on screen. Otherwise how many
          // tags there are to choose from.
          count: one == null ? null : countOf(one.id),
          opens: true,
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
    );
  }
}
