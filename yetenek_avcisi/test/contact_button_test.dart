import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:yetenek_avcisi/app_services.dart';
import 'package:yetenek_avcisi/widgets/explore/explore_player_card.dart';

/// "İletişim iste" yalnızca scout hesaplarında görünür.
void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  tearDown(() => currentUserNotifier.value = null);

  final player = PlayerListItem.fromJson({
    'id': 7,
    'name': 'Emre Karaca',
    'age': 19,
    'position': 'Orta Saha',
    'overall_rating': 84,
  });

  Future<void> pumpCard(WidgetTester t, String role) async {
    currentUserNotifier.value = AuthenticatedUser.fromJson({
      'id': 1,
      'full_name': 'Test',
      'email': 't@example.com',
      'role': role,
      'is_verified': true,
    });
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExplorePlayerCard(
              player: player,
              onOpenSheet: () {},
              onQuickContact: () {},
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('futbolcu iletişim düğmesini görmez', (t) async {
    await pumpCard(t, 'Futbolcu');
    expect(find.text('İletişim iste'), findsNothing);
  });

  testWidgets('scout iletişim düğmesini görür', (t) async {
    await pumpCard(t, 'Scout');
    expect(find.text('İletişim iste'), findsOneWidget);
  });
}
