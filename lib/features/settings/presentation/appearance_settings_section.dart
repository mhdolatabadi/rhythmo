import 'package:rhythmo/core/design/components/page_body.dart';
import 'package:rhythmo/features/settings/presentation/settings_group.dart';
import 'package:rhythmo/core/design/design.dart';
import 'package:flutter/material.dart';
import 'package:rhythmo/app/app_preferences.dart';
import 'package:rhythmo/core/widgets/rhythmo_icons.dart';

String themeModeLabel(ThemeMode mode) => switch (mode) {
      ThemeMode.system => 'همراه تنظیم دستگاه',
      ThemeMode.light => 'روشن',
      ThemeMode.dark => 'تیره',
    };

class AppearanceSettingsSection extends StatelessWidget {
  const AppearanceSettingsSection({super.key, required this.preferences});
  final AppPreferencesController preferences;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: preferences,
        builder: (context, _) => SettingsGroup(
          label: 'ظاهر و موسیقی من',
          children: [
            ListTile(
                title: const Text('حالت نمایش'),
                subtitle: Text(themeModeLabel(preferences.value.themeMode)),
                onTap: () => showModalBottomSheet<void>(
                    context: context,
                    useSafeArea: true,
                    builder: (sheetContext) =>
                        Column(mainAxisSize: MainAxisSize.min, children: [
                          for (final mode in ThemeMode.values)
                            ListTile(
                                title: Text(themeModeLabel(mode)),
                                selected: preferences.value.themeMode == mode,
                                onTap: () {
                                  preferences.update(themeMode: mode);
                                  Navigator.pop(sheetContext);
                                }),
                        ]))),
            const SizedBox(height: 4),
            ListTile(
                title: const Text('مدیریت تب‌ها'),
                subtitle: const Text(
                    'نمایش، پنهان‌کردن و جابه‌جایی بخش‌های «موسیقی من»'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) =>
                        ManageTabsScreen(preferences: preferences)))),
          ],
        ),
      );
}

class ManageTabsScreen extends StatelessWidget {
  const ManageTabsScreen({super.key, required this.preferences});
  final AppPreferencesController preferences;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('مدیریت تب‌ها')),
        body: RhythmoPageBody(
            child: ListenableBuilder(
                listenable: preferences,
                builder: (context, _) {
                  final settings = preferences.value;
                  return ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(RhythmoSpace.lg,
                          RhythmoSpace.sm, RhythmoSpace.lg, RhythmoSpace.xxl),
                      buildDefaultDragHandles: false,
                      itemCount: settings.order.length,
                      onReorderItem: (oldIndex, newIndex) {
                        final order = [...settings.order];
                        order.insert(newIndex, order.removeAt(oldIndex));
                        preferences.update(order: order);
                      },
                      itemBuilder: (context, index) {
                        final tab = settings.order[index];
                        return ListTile(
                            key: ValueKey(tab),
                            title: Text(tab.label),
                            subtitle: switch (tab) {
                              LibraryTab.tracks =>
                                const Text('همیشه نمایش داده می‌شود'),
                              LibraryTab.newOnDevice =>
                                const Text('فقط در اپ اندروید'),
                              _ => null,
                            },
                            leading: Checkbox(
                                value: !settings.hidden.contains(tab),
                                onChanged: tab == LibraryTab.tracks
                                    ? null
                                    : (show) {
                                        final hidden = {...settings.hidden};
                                        if (show == true) {
                                          hidden.remove(tab);
                                        } else {
                                          hidden.add(tab);
                                        }
                                        preferences.update(hidden: hidden);
                                      }),
                            trailing: ReorderableDragStartListener(
                                index: index,
                                child: const Tooltip(
                                    message: 'برای جابه‌جایی بکش',
                                    child: SizedBox.square(
                                        dimension: 48,
                                        child: Icon(
                                            RhythmoIcons.dotsSixVertical)))));
                      });
                })),
      );
}
