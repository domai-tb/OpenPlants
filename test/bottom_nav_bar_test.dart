import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:openplants/core/constants.dart';
import 'package:openplants/l10n/l10n.dart';
import 'package:openplants/l10n/l10n_x.dart';
import 'package:openplants/pages/home/page_navigator.dart';
import 'package:openplants/pages/home/widgets/bottom_nav_bar.dart';
import 'package:openplants/pages/home/widgets/bottom_nav_bar_item.dart';

Widget buildNavBar({
  required PageItem currentPage,
  void Function(PageItem)? onSelectedPage,
  double bottomInset = 0,
}) {
  return MaterialApp(
    localizationsDelegates: appLocalizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        padding: EdgeInsets.only(bottom: bottomInset),
        viewPadding: EdgeInsets.only(bottom: bottomInset),
      ),
      child: child!,
    ),
    home: Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: BottomNavBar(
          currentPage: currentPage,
          pages: orderedPageItems(),
          onSelectedPage: onSelectedPage ?? (_) {},
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('BottomNavBar renders 3 items', (tester) async {
    await tester.pumpWidget(
      buildNavBar(currentPage: PageItem.dashboard),
    );
    await tester.pumpAndSettle();

    expect(find.byType(BottomNavBarItem), findsNWidgets(3));
  });

  testWidgets('BottomNavBar keeps its content height above a three-button system navigation inset', (tester) async {
    const bottomInset = 48.0;
    await tester.pumpWidget(buildNavBar(currentPage: PageItem.dashboard, bottomInset: bottomInset));
    await tester.pumpAndSettle();

    final navBar = find.byType(BottomNavBar);
    final container = find.descendant(of: navBar, matching: find.byType(Container)).first;

    expect(tester.getSize(navBar).height, bottomNavBarHeight + bottomInset);
    expect(tester.getSize(container).height, bottomNavBarHeight);
    expect(tester.getBottomLeft(container).dy, tester.getBottomLeft(navBar).dy - bottomInset);
    expect(tester.takeException(), isNull);
  });

  testWidgets('BottomNavBar shows correct localized labels', (tester) async {
    await tester.pumpWidget(
      buildNavBar(currentPage: PageItem.dashboard),
    );
    await tester.pumpAndSettle();

    expect(find.text('My Plants'), findsOneWidget);
    expect(find.text('Care Schedule'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
  });

  testWidgets('active item is highlighted when currentPage matches', (tester) async {
    await tester.pumpWidget(
      buildNavBar(currentPage: PageItem.dashboard),
    );
    await tester.pumpAndSettle();

    final items = tester
        .widgetList<BottomNavBarItem>(
          find.byType(BottomNavBarItem),
        )
        .toList();

    expect(items[0].isActive, isTrue);
    expect(items[1].isActive, isFalse);
    expect(items[2].isActive, isFalse);
  });

  testWidgets('tapping inactive item calls onSelectedPage', (tester) async {
    PageItem? selected;
    await tester.pumpWidget(
      buildNavBar(
        currentPage: PageItem.dashboard,
        onSelectedPage: (page) => selected = page,
      ),
    );
    await tester.pumpAndSettle();

    // Tap the Care Schedule icon (inactive, uses outlined icon)
    await tester.tap(find.byIcon(Icons.event_note_outlined));
    await tester.pumpAndSettle();

    expect(selected, equals(PageItem.careSchedule));
  });

  testWidgets('tapping an inactive item label calls onSelectedPage', (tester) async {
    PageItem? selected;
    await tester.pumpWidget(
      buildNavBar(
        currentPage: PageItem.dashboard,
        onSelectedPage: (page) => selected = page,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Care Schedule'));
    await tester.pumpAndSettle();

    expect(selected, PageItem.careSchedule);
  });

  testWidgets('BottomNavBarItem shows active icon when isActive is true', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: appLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: BottomNavBarItem(
            title: 'Test',
            activeIcon: Icons.star,
            inactiveIcon: Icons.star_border,
            onTap: () {},
            isActive: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final icon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(BottomNavBarItem),
        matching: find.byType(Icon),
      ),
    );

    expect(icon.icon, equals(Icons.star));
  });
}
