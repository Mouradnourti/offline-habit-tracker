/// Parses pasted flashcards (CSV or tab-separated, e.g. an Anki/Quizlet export).
/// Pure Dart.
library;

class CardDraft {
  const CardDraft(this.deck, this.front, this.back);
  final String deck;
  final String front;
  final String back;
}

class CardsCsvResult {
  const CardsCsvResult(this.cards, this.skipped);
  final List<CardDraft> cards;

  /// Non-empty lines that could not be turned into a card.
  final int skipped;
}

/// Accepts two columns (front, back) or three (deck, front, back). Fields may
/// be quoted with "..." and may then contain separators and line breaks. A
/// first row of "front,back" / "deck,front,back" is treated as a header.
/// [defaultDeck] is used for two-column rows.
CardsCsvResult parseCardsCsv(String input, {String defaultDeck = ''}) {
  final text = input.replaceFirst('﻿', '').replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  if (text.trim().isEmpty) return const CardsCsvResult([], 0);

  // Tab wins if the first line has one (Anki/Quizlet), otherwise comma/semicolon.
  final firstLine = text.split('\n').firstWhere((l) => l.trim().isNotEmpty);
  final sep = firstLine.contains('\t')
      ? '\t'
      : (firstLine.contains(',') || !firstLine.contains(';') ? ',' : ';');

  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  var cellWasQuoted = false;

  void endCell() {
    row.add(cell.toString());
    cell.clear();
    cellWasQuoted = false;
  }

  void endRow() {
    endCell();
    if (row.any((c) => c.trim().isNotEmpty)) rows.add(row);
    row = <String>[];
  }

  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"' && cell.isEmpty && !cellWasQuoted) {
      inQuotes = true;
      cellWasQuoted = true;
    } else if (ch == sep) {
      endCell();
    } else if (ch == '\n') {
      endRow();
    } else {
      cell.write(ch);
    }
  }
  endRow();

  if (rows.isNotEmpty) {
    final h = rows.first.map((c) => c.trim().toLowerCase()).toList();
    final header = (h.length == 2 && h[0] == 'front' && h[1] == 'back') ||
        (h.length >= 3 && h[0] == 'deck' && h[1] == 'front' && h[2] == 'back');
    if (header) rows.removeAt(0);
  }

  final cards = <CardDraft>[];
  var skipped = 0;
  for (final r in rows) {
    final c = [for (final x in r) x.trim()];
    String deck, front, back;
    if (c.length >= 3) {
      deck = c[0];
      front = c[1];
      back = c[2];
    } else if (c.length == 2) {
      deck = defaultDeck;
      front = c[0];
      back = c[1];
    } else {
      skipped++;
      continue;
    }
    if (front.isEmpty || back.isEmpty) {
      skipped++;
      continue;
    }
    cards.add(CardDraft(deck.isEmpty ? defaultDeck : deck, front, back));
  }
  return CardsCsvResult(cards, skipped);
}
