import 'package:flutter/material.dart';
import 'package:flutter_study/module/usecase/pages/home/HomePage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('窄屏和放大文字下保持双列且没有布局溢出', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2),
          ),
          child: child!,
        ),
        home: HomePage(),
      ),
    );
    final first = tester.getTopLeft(find.text('Animation & Transitions'));
    final second = tester.getTopLeft(find.text('Riverpod Basics'));
    expect(second.dx, greaterThan(first.dx));
    expect(tester.takeException(), isNull);
  });
}
