import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_demo/build_info.dart';
import 'package:mobile_demo/main.dart';

void main() {
  testWidgets('a pipeline build shows where it came from', (tester) async {
    await tester.pumpWidget(
      const DemoApp(
        info: BuildInfo(number: 1790000000, commit: 'abcdef1234567'),
      ),
    );
    expect(find.text('1790000000'), findsOneWidget);
    expect(find.text('abcdef1'), findsOneWidget);
  });

  testWidgets('a local build says so', (tester) async {
    await tester.pumpWidget(const DemoApp());
    expect(find.text('Local build'), findsOneWidget);
  });
}
