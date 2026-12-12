import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:expensesapp/app/app.dart';
import 'package:expensesapp/features/transactions/application/transaction_providers.dart';

void main() {
  testWidgets('App shell renders 4 navigation tabs', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          transactionsStreamProvider.overrideWith((ref) => Stream.value([])),
          categoriesStreamProvider.overrideWith((ref) => Stream.value([])),
          onboardingCompletedStreamProvider
              .overrideWith((ref) => Stream.value(true)),
          userNameStreamProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: const ExpensesApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Insights'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('No transactions yet'), findsOneWidget);
  });
}
