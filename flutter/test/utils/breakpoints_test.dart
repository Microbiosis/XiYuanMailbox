import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xiyuan_mailbox/utils/breakpoints.dart';

Widget _wrapWithWidth(double width, Widget child) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: Size(width, 800)),
      child: child,
    ),
  );
}

void main() {
  group('Breakpoints.of', () {
    testWidgets('width 400 → mobile', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        400,
        Builder(builder: (context) {
          expect(Breakpoints.of(context), ScreenSize.mobile);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('width 600 → tablet (boundary)', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        600,
        Builder(builder: (context) {
          expect(Breakpoints.of(context), ScreenSize.tablet);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('width 750 → tablet', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        750,
        Builder(builder: (context) {
          expect(Breakpoints.of(context), ScreenSize.tablet);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('width 900 → desktop (boundary)', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        900,
        Builder(builder: (context) {
          expect(Breakpoints.of(context), ScreenSize.desktop);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('width 1200 → desktop', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        1200,
        Builder(builder: (context) {
          expect(Breakpoints.of(context), ScreenSize.desktop);
          return const SizedBox();
        }),
      ));
    });
  });

  group('Breakpoints.isMobile / isDesktop', () {
    testWidgets('mobile width → isMobile true, isDesktop false', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        400,
        Builder(builder: (context) {
          expect(Breakpoints.isMobile(context), true);
          expect(Breakpoints.isDesktop(context), false);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('desktop width → isDesktop true, isMobile false', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        1200,
        Builder(builder: (context) {
          expect(Breakpoints.isMobile(context), false);
          expect(Breakpoints.isDesktop(context), true);
          return const SizedBox();
        }),
      ));
    });
  });

  group('Breakpoints.horizontalPadding', () {
    testWidgets('mobile → 8', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        400,
        Builder(builder: (context) {
          expect(Breakpoints.horizontalPadding(context), 8);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('tablet → 24', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        750,
        Builder(builder: (context) {
          expect(Breakpoints.horizontalPadding(context), 24);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('desktop → 48', (tester) async {
      await tester.pumpWidget(_wrapWithWidth(
        1200,
        Builder(builder: (context) {
          expect(Breakpoints.horizontalPadding(context), 48);
          return const SizedBox();
        }),
      ));
    });
  });
}
