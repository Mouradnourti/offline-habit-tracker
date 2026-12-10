import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/domain/cards_csv.dart';

void main() {
  test('two columns use the default deck', () {
    final r = parseCardsCsv('Peru,Lima\nChile,Santiago', defaultDeck: 'Geo');
    expect(r.cards.map((c) => (c.deck, c.front, c.back)),
        [('Geo', 'Peru', 'Lima'), ('Geo', 'Chile', 'Santiago')]);
    expect(r.skipped, 0);
  });

  test('three columns carry the deck; header row is skipped', () {
    final r = parseCardsCsv('deck,front,back\nBio,Cell,Basic unit\nChem,H2O,Water');
    expect(r.cards.length, 2);
    expect(r.cards.first.deck, 'Bio');
  });

  test('quotes, commas, doubled quotes and line breaks inside a field', () {
    final r = parseCardsCsv('"Say ""hi"", then wave","line 1\nline 2"\nplain,answer');
    expect(r.cards.first.front, 'Say "hi", then wave');
    expect(r.cards.first.back, 'line 1\nline 2');
    expect(r.cards.last.front, 'plain');
  });

  test('tab separated (Anki / Quizlet) and Windows line endings', () {
    final r = parseCardsCsv('a, b\tc\r\nd\te\r\n');
    expect(r.cards.map((c) => c.front), ['a, b', 'd']);
    expect(r.cards.map((c) => c.back), ['c', 'e']);
  });

  test('semicolon separated', () {
    final r = parseCardsCsv('uno;one\ndos;two');
    expect(r.cards.length, 2);
  });

  test('incomplete rows are skipped and counted; blank input is empty', () {
    final r = parseCardsCsv('only one column\nq,\n,a\nok,fine');
    expect(r.cards.length, 1);
    expect(r.skipped, 3);
    expect(parseCardsCsv('  \n ').cards, isEmpty);
  });

  test('byte order mark is ignored', () {
    final r = parseCardsCsv('﻿front,back\nx,y');
    expect(r.cards.single.front, 'x');
  });
}
