import 'package:flutter_test/flutter_test.dart';
import 'package:yetenek_avcisi/services/multi_upload_service.dart';

void main() {
  test('poll delay starts short and never exceeds 10 seconds', () {
    final delays = [
      for (var i = 0; i < 40; i++) MultiUploadService.pollDelay(i).inSeconds,
    ];

    expect(delays.first, 2);
    expect(delays.reduce((a, b) => a > b ? a : b), 10);
    for (var i = 1; i < delays.length; i++) {
      expect(
        delays[i],
        greaterThanOrEqualTo(delays[i - 1]),
        reason: 'bekleme süresi azalmamalı',
      );
    }
  });

  test('a six minute budget needs far fewer requests than fixed 3s polling', () {
    var elapsed = 0;
    var requests = 0;
    while (elapsed < 360) {
      elapsed += MultiUploadService.pollDelay(requests).inSeconds;
      requests++;
    }
    expect(requests, lessThan(60));
  });
}
