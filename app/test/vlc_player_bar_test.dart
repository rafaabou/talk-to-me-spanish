import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talk_to_me_spanish/services/playlist_audio_controller.dart';
import 'package:talk_to_me_spanish/widgets/vlc_player_bar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows the VLC controls, time and both sliders', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = PlaylistAudioController();
    await controller.load([
      PlaylistTrack.es(
        'Llamo por el anuncio de la habitación, ¿sigue disponible?',
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: VlcPlayerBar(controller: controller, lang: 'en'),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.skip_previous), findsOneWidget);
    expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    expect(find.byIcon(Icons.stop), findsOneWidget);
    expect(find.byIcon(Icons.skip_next), findsOneWidget);
    expect(find.byIcon(Icons.repeat), findsOneWidget);
    expect(find.byIcon(Icons.shuffle), findsOneWidget);
    expect(find.byIcon(Icons.volume_up), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(2));
    expect(find.text('0:00'), findsNWidgets(2));
    expect(find.textContaining('Llamo por el anuncio'), findsOneWidget);
  });
}
