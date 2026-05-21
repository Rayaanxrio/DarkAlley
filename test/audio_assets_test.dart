import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all gameplay sound cues exist', () {
    const cues = [
      'industrial.ogg',
      'after3dash.wav',
      'After3zombieskill.wav',
      'after6enemies.wav',
      'Afterdeath.wav',
      'atstart.wav',
      'beforeboss.wav',
      'Gameover.wav',
      'lowhealth.wav',
    ];

    for (final cue in cues) {
      expect(File('assets/audio/$cue').existsSync(), true, reason: cue);
    }
  });

  test('death cue is a two second one-shot asset', () {
    final file = File('assets/audio/Afterdeath.wav');
    final bytes = file.readAsBytesSync();
    final data = ByteData.sublistView(Uint8List.fromList(bytes));

    expect(ascii.decode(bytes.sublist(0, 4)), 'RIFF');
    expect(ascii.decode(bytes.sublist(8, 12)), 'WAVE');

    var offset = 12;
    int? byteRate;
    int? blockAlign;
    int? dataBytes;
    while (offset < bytes.length - 8) {
      final id = ascii.decode(bytes.sublist(offset, offset + 4));
      final size = data.getInt32(offset + 4, Endian.little);
      if (id == 'fmt ') {
        byteRate = data.getInt32(offset + 16, Endian.little);
        blockAlign = data.getInt16(offset + 20, Endian.little);
      }
      if (id == 'data') {
        dataBytes = size;
        break;
      }
      offset += 8 + size;
    }

    expect(byteRate, isNotNull);
    expect(blockAlign, isNotNull);
    expect(dataBytes, isNotNull);
    expect(dataBytes! % blockAlign!, 0);
    expect(dataBytes / byteRate!, 2.0);
  });
}
