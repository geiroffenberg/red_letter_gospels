import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(MobileAds.instance.initialize());
  runApp(const RedLetterGospelsApp());
}

class RedLetterGospelsApp extends StatelessWidget {
  const RedLetterGospelsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF4CAF50)),
      useMaterial3: true,
    );
    return MaterialApp(
      title: 'Red Letter Gospels',
      theme: base.copyWith(
        textTheme: GoogleFonts.ubuntuTextTheme(base.textTheme),
      ),
      home: const ReaderScreen(),
    );
  }
}

class ReaderScreen extends StatefulWidget {
  const ReaderScreen({super.key});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  static const _assetPath = 'assets/bible/kjv_edited.json';
  static const _searchDialogTag = 'search-dialog';

  final ItemScrollController _scrollController = ItemScrollController();
  final ItemPositionsListener _positionsListener = ItemPositionsListener.create();
  final TextEditingController _searchController = TextEditingController();

  late final Future<_BibleData> _dataFuture = _loadBible();

  ReaderMode _mode = ReaderMode.all;
  bool _largeText = false;
  String _searchQuery = '';
  String _activeBookName = 'Matthew';

  _BibleData? _lastBuiltData;
  List<_ReaderItem>? _lastBuiltItems;
  int? _pendingScrollAnchorAllIndex;
  bool _scrollRestoreScheduled = false;
  bool _bookTrackingScheduled = false;

  @override
  void initState() {
    super.initState();
    _positionsListener.itemPositions.addListener(_onScrollPositionsChanged);
  }

  @override
  void dispose() {
    _positionsListener.itemPositions.removeListener(_onScrollPositionsChanged);
    _searchController.dispose();
    super.dispose();
  }

  Future<_BibleData> _loadBible() async {
    final raw = await rootBundle.loadString(_assetPath);
    final normalized = '[${raw.trim()}]';
    final decoded = jsonDecode(normalized) as List<dynamic>;

    final verses = decoded
        .cast<Map<String, dynamic>>()
        .map(BibleVerse.fromJson)
        .toList(growable: false);

    final indexByBook = <String, int>{};
    final indexByKey = <VerseKey, int>{};
    for (var i = 0; i < verses.length; i++) {
      final name = verses[i].bookName;
      indexByBook.putIfAbsent(name, () => i);
      indexByKey[verses[i].key] = i;
    }

    return _BibleData(
      verses: verses,
      firstIndexByBookName: indexByBook,
      allIndexByKey: indexByKey,
    );
  }

  void _jumpToBook(_BibleData data, String bookName) {
    final idx = data.firstIndexByBookName[bookName];
    if (idx == null) return;
    setState(() => _activeBookName = bookName);
    _scrollController.scrollTo(
      index: idx,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  void _showInfo() {
    showDialog<void>(
      context: context,
      builder: (context) {
        const headerBg = Color(0xFF4CAF50);
        const headerFg = Color(0xFF7B1B1B);
        const bodyBg = Color(0xFFF3EFB4);
        final dividerColor = Colors.black.withValues(alpha: 0.35);

        Widget sectionTitle(String text) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: dividerColor, width: 1)),
            ),
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
          );
        }

        Widget paragraph(String text) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(text, style: const TextStyle(height: 1.25)),
          );
        }

        Widget buttonRow(IconData icon, String text) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(icon, size: 22, color: Colors.black87),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(text, style: const TextStyle(height: 1.25))),
              ],
            ),
          );
        }

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: Container(
            decoration: BoxDecoration(
              color: bodyBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: dividerColor, width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: headerBg,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                    border: Border(bottom: BorderSide(color: dividerColor, width: 2)),
                  ),
                  child: const Text(
                    'RED LETTER GOSPELS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      color: headerFg,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        sectionTitle('APP INFO:'),
                        paragraph(
                          'Description: A tool to help Bible readers focus on the "red letters", the direct '
                          'teachings of Jesus as recorded in the four gospels.\n\n'
                          'The black-letter verses can be turned on and off, this way it\'s simple to focus '
                          'on the red-letter verses, but without losing the context.',
                        ),
                        paragraph('Author: METAMIND'),
                        sectionTitle('BUTTONS:'),
                        buttonRow(Icons.format_color_text, 'On/Off verses with red letters.'),
                        buttonRow(Icons.search, 'Search for verses according to your input.'),
                        buttonRow(Icons.text_fields, 'Toggle between normal and Large text.'),
                        sectionTitle('ABOUT THE TRANSLATION:'),
                        paragraph(
                          'The King James Version (KJV), also called the Authorized Version, was first '
                          'published in 1611. Translated by a group of scholars under the direction of '
                          'King James I of England, it is celebrated for its beautiful, dignified, and '
                          'powerful language. For centuries, the KJV has been loved for its literary '
                          'excellence and spiritual depth, and it continues to be a favorite among many '
                          'Christians today.',
                        ),
                        const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: dividerColor, width: 1)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('CLOSE'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openSearchDialog() async {
    if (_mode == ReaderMode.search) {
      setState(() {
        _mode = ReaderMode.all;
        _searchQuery = '';
      });
      _scheduleScrollRestore();
      return;
    }

    final result = await showDialog<String>(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        const headerBg = Color(0xFF4CAF50);
        const headerFg = Color(0xFF7B1B1B);
        const bodyBg = Color(0xFFF3EFB4);
        final dividerColor = Colors.black.withValues(alpha: 0.35);

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: Container(
            decoration: BoxDecoration(
              color: bodyBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: dividerColor, width: 2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: headerBg,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                    border: Border(bottom: BorderSide(color: dividerColor, width: 2)),
                  ),
                  child: const Text(
                    'SEARCH',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: headerFg,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: TextField(
                    key: const ValueKey(_searchDialogTag),
                    controller: _searchController,
                    autofocus: true,
                    decoration: const InputDecoration(
                      hintText: 'Enter a word or phrase',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (v) => Navigator.of(context).pop(v),
                  ),
                ),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: dividerColor, width: 1)),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(null),
                        child: const Text('CANCEL'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => Navigator.of(context).pop(_searchController.text),
                        child: const Text('SEARCH'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;

    if (result == null) return;
    _searchController.text = result;
    _captureAndSetPendingAnchor();
    setState(() {
      _mode = ReaderMode.search;
      _searchQuery = result;
    });
    _scheduleScrollRestore();
  }

  List<_ReaderItem> _buildItems(_BibleData data) {
    Iterable<BibleVerse> filtered = data.verses;
    if (_mode == ReaderMode.redOnly) {
      filtered = filtered.where((v) => v.hasRedLetters);
    } else if (_mode == ReaderMode.search) {
      final q = _searchQuery.trim().toLowerCase();
      if (q.isNotEmpty) {
        filtered = filtered.where((v) => v.searchableText.contains(q));
      } else {
        filtered = const <BibleVerse>[];
      }
    }

    final items = <_ReaderItem>[];
    BibleVerse? prev;
    for (final v in filtered) {
      final allIndex = data.allIndexByKey[v.key]!;
      if (prev != null && !_isAdjacent(prev, v)) {
        items.add(const _ReaderItem.separator());
      }
      items.add(_ReaderItem.verse(v, allIndex));
      prev = v;
    }
    return items;
  }

  void _captureAndSetPendingAnchor() {
    final data = _lastBuiltData;
    if (data == null) return;
    final items = _lastBuiltItems;
    final visibleIndex = _topVisibleIndex();
    if (visibleIndex == null) return;

    if (_mode == ReaderMode.all) {
      _pendingScrollAnchorAllIndex = visibleIndex;
      return;
    }

    if (items == null || visibleIndex < 0 || visibleIndex >= items.length) return;
    for (var i = visibleIndex; i < items.length; i++) {
      final item = items[i];
      if (!item.isSeparator) {
        _pendingScrollAnchorAllIndex = item.allIndex;
        return;
      }
    }
  }

  void _scheduleScrollRestore() {
    if (_scrollRestoreScheduled) return;
    _scrollRestoreScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Give route transitions (e.g. dialog close) a beat.
      await Future<void>.delayed(const Duration(milliseconds: 1));
      if (!mounted) return;

      final pendingAnchor = _pendingScrollAnchorAllIndex;
      final data = _lastBuiltData;
      final items = _lastBuiltItems;
      if (pendingAnchor == null || data == null) {
        _scrollRestoreScheduled = false;
        return;
      }

      try {
        if (!_scrollController.isAttached) {
          _scrollRestoreScheduled = false;
          return;
        }

        if (_mode == ReaderMode.all) {
          _scrollController.jumpTo(index: pendingAnchor);
        } else {
          final currentItems = items ?? _buildItems(data);
          final idx = currentItems.indexWhere(
            (it) => !it.isSeparator && (it.allIndex ?? -1) >= pendingAnchor,
          );
          final target = idx == -1
              ? currentItems.indexWhere((it) => !it.isSeparator)
              : idx;
          if (target >= 0) {
            _scrollController.jumpTo(index: target);
          }
        }
      } finally {
        _pendingScrollAnchorAllIndex = null;
        _scrollRestoreScheduled = false;
      }
    });
  }

  int? _topVisibleIndex() {
    final positions = _positionsListener.itemPositions.value;
    if (positions.isEmpty) return null;

    final candidates = positions.where((p) => p.itemTrailingEdge > 0);
    if (candidates.isEmpty) return null;

    final aboveTop = candidates.where((p) => p.itemLeadingEdge >= 0);
    final best = (aboveTop.isNotEmpty ? aboveTop : candidates)
        .reduce((a, b) => a.itemLeadingEdge < b.itemLeadingEdge ? a : b);
    return best.index;
  }

  void _onScrollPositionsChanged() {
    if (_bookTrackingScheduled) return;
    _bookTrackingScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bookTrackingScheduled = false;
      if (!mounted) return;
      if (_mode != ReaderMode.all) return;
      final data = _lastBuiltData;
      if (data == null) return;
      final idx = _topVisibleIndex();
      if (idx == null || idx < 0 || idx >= data.verses.length) return;
      final bookName = data.verses[idx].bookName;
      if (bookName != _activeBookName) {
        setState(() => _activeBookName = bookName);
      }
    });
  }

  bool _isAdjacent(BibleVerse a, BibleVerse b) {
    if (a.book != b.book) return false;
    if (a.chapter == b.chapter) return b.verse == a.verse + 1;
    if (b.chapter == a.chapter + 1) return b.verse == 1;
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<_BibleData>(
        future: _dataFuture,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(child: Text('Failed to load text: ${snap.error}'));
          }

          final data = snap.requireData;
          final items = _buildItems(data);
          final fontSize = _largeText ? 20.0 : 16.0;

          _lastBuiltData = data;
          _lastBuiltItems = _mode == ReaderMode.all ? null : items;

          return Column(
            children: [
              SafeArea(
                bottom: false,
                child: _TopBookBar(
                  selectedBookName: _activeBookName,
                  onTap: (bookName) => _jumpToBook(data, bookName),
                ),
              ),
              Expanded(
                child: ScrollablePositionedList.builder(
                  itemScrollController: _scrollController,
                  itemPositionsListener: _positionsListener,
                  itemCount: _mode == ReaderMode.all ? data.verses.length : items.length,
                  itemBuilder: (context, index) {
                    if (_mode == ReaderMode.all) {
                      final verse = data.verses[index];
                      final prev = index > 0 ? data.verses[index - 1] : null;
                      final showBookHeader = prev == null || prev.book != verse.book;
                      final showChapterHeader = prev == null ||
                          prev.book != verse.book ||
                          prev.chapter != verse.chapter;
                      return _VerseRow(
                        verse: verse,
                        fontSize: fontSize,
                        showBookHeader: showBookHeader,
                        showChapterHeader: showChapterHeader,
                      );
                    }
                    final item = items[index];
                    if (item.isSeparator) {
                      return const _GapSeparator();
                    }
                    return _VerseRow(
                      verse: item.verse!,
                      fontSize: fontSize,
                      showBookHeader: false,
                      showChapterHeader: false,
                      highlightQuery: _mode == ReaderMode.search ? _searchQuery : null,
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _BottomToolbar(
              mode: _mode,
              largeText: _largeText,
              activeBookName: _activeBookName,
              onRedOnly: () {
                _captureAndSetPendingAnchor();
                setState(() {
                  _mode = _mode == ReaderMode.redOnly ? ReaderMode.all : ReaderMode.redOnly;
                });
                _scheduleScrollRestore();
              },
              onSearch: _openSearchDialog,
              onFontToggle: () => setState(() => _largeText = !_largeText),
              onInfo: _showInfo,
            ),
            const _BottomAdBanner(),
          ],
        ),
      ),
    );
  }
}

enum ReaderMode { all, redOnly, search }

class BibleVerse {
  const BibleVerse({
    required this.bookName,
    required this.book,
    required this.chapter,
    required this.verse,
    required this.text,
  });

  final String bookName;
  final int book;
  final int chapter;
  final int verse;
  final String text;

  VerseKey get key => VerseKey(book: book, chapter: chapter, verse: verse);

  bool get hasRedLetters => text.contains('\u2039') && text.contains('\u203a');

  String get abbrev {
    return switch (bookName) {
      'Matthew' => 'MAT',
      'Mark' => 'MRK',
      'Luke' => 'LUK',
      'John' => 'JOH',
      _ => bookName.characters.take(3).toString().toUpperCase(),
    };
  }

  String get reference => '$abbrev $chapter $verse';

  String get searchableText => _stripRedMarkers(_sanitizeVerseText(text)).toLowerCase();

  static BibleVerse fromJson(Map<String, dynamic> json) {
    return BibleVerse(
      bookName: json['book_name'] as String,
      book: (json['book'] as num).toInt(),
      chapter: (json['chapter'] as num).toInt(),
      verse: (json['verse'] as num).toInt(),
      text: json['text'] as String,
    );
  }
}

String _stripRedMarkers(String s) => s.replaceAll('\u2039', '').replaceAll('\u203a', '');

String _sanitizeVerseText(String s) {
  // Remove pilcrow paragraph marks used in some sources.
  return s.replaceAll('\u00b6', '').trimLeft();
}

List<_TextRun> _parseRedRuns(String text) {
  text = _sanitizeVerseText(text);
  final runs = <_TextRun>[];
  var i = 0;
  while (i < text.length) {
    final start = text.indexOf('\u2039', i);
    if (start == -1) {
      runs.add(_TextRun(text.substring(i), isRed: false));
      break;
    }
    if (start > i) {
      runs.add(_TextRun(text.substring(i, start), isRed: false));
    }
    final end = text.indexOf('\u203a', start + 1);
    if (end == -1) {
      runs.add(_TextRun(text.substring(start + 1), isRed: true));
      break;
    }
    runs.add(_TextRun(text.substring(start + 1, end), isRed: true));
    i = end + 1;
  }
  return runs.where((r) => r.text.isNotEmpty).toList(growable: false);
}

class _TextRun {
  const _TextRun(this.text, {required this.isRed});
  final String text;
  final bool isRed;
}

class _VerseRow extends StatelessWidget {
  const _VerseRow({
    required this.verse,
    required this.fontSize,
    required this.showBookHeader,
    required this.showChapterHeader,
    this.highlightQuery,
  });

  final BibleVerse verse;
  final double fontSize;
  final bool showBookHeader;
  final bool showChapterHeader;
  final String? highlightQuery;

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(fontSize: fontSize, height: 1.35, color: Colors.black87);
    final refStyle = baseStyle.copyWith(
      color: Colors.blue,
      fontWeight: FontWeight.w700,
    );
    final redStyle = baseStyle.copyWith(color: Colors.red.shade700);
    final q = highlightQuery?.trim();
    final highlightEnabled = q != null && q.isNotEmpty;
    final highlightBg = const Color(0xFFFFF59D).withValues(alpha: 0.85);

    final spans = <InlineSpan>[
      TextSpan(text: '${verse.reference} ', style: refStyle),
      for (final run in _parseRedRuns(verse.text))
        if (!highlightEnabled)
          TextSpan(text: run.text, style: run.isRed ? redStyle : baseStyle)
        else
          ..._highlightSpans(
            run.text,
            query: q,
            baseStyle: run.isRed ? redStyle : baseStyle,
            highlightBg: highlightBg,
          ),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showBookHeader) ...[
            const SizedBox(height: 10),
            Text(
              'THE GOSPEL OF ${verse.bookName.toUpperCase()}',
              style: TextStyle(
                fontSize: (fontSize + 12).clamp(24, 32),
                height: 1.1,
                fontWeight: FontWeight.w900,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (showChapterHeader) ...[
            const SizedBox(height: 6),
            Text(
              'CHAPTER ${verse.chapter}',
              style: TextStyle(
                fontSize: (fontSize + 2).clamp(16, 22),
                fontWeight: FontWeight.w800,
                color: Colors.blue.shade800,
              ),
            ),
          ],
          RichText(text: TextSpan(children: spans)),
        ],
      ),
    );
  }
}

List<InlineSpan> _highlightSpans(
  String text, {
  required String query,
  required TextStyle baseStyle,
  required Color highlightBg,
}) {
  final spans = <InlineSpan>[];
  final lower = text.toLowerCase();
  final q = query.toLowerCase();

  var start = 0;
  while (true) {
    final idx = lower.indexOf(q, start);
    if (idx == -1) {
      if (start < text.length) {
        spans.add(TextSpan(text: text.substring(start), style: baseStyle));
      }
      break;
    }
    if (idx > start) {
      spans.add(TextSpan(text: text.substring(start, idx), style: baseStyle));
    }
    final end = idx + q.length;
    spans.add(
      TextSpan(
        text: text.substring(idx, end),
        style: baseStyle.copyWith(backgroundColor: highlightBg),
      ),
    );
    start = end;
  }
  return spans;
}

class _GapSeparator extends StatelessWidget {
  const _GapSeparator();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 2),
      child: Center(
        child: Text(
          '…',
          style: TextStyle(fontSize: 18, color: Colors.black45, height: 1),
        ),
      ),
    );
  }
}

class _TopBookBar extends StatelessWidget {
  const _TopBookBar({required this.onTap, required this.selectedBookName});

  static const double barHeight = 56;

  final void Function(String bookName) onTap;
  final String selectedBookName;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).colorScheme.primary;
    final fg = Theme.of(context).colorScheme.onPrimary;
    const selectedBg = Color(0xFF2E7D32);
    return SizedBox(
      height: barHeight,
      child: Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: BorderSide(color: Colors.black.withValues(alpha: 0.25), width: 1),
        ),
      ),
      child: Row(
        children: [
          _TopButton(
            label: 'MATT',
            onPressed: () => onTap('Matthew'),
            fg: fg,
            bg: selectedBookName == 'Matthew' ? selectedBg : bg,
            showRightDivider: true,
          ),
          _TopButton(
            label: 'MARK',
            onPressed: () => onTap('Mark'),
            fg: fg,
            bg: selectedBookName == 'Mark' ? selectedBg : bg,
            showRightDivider: true,
          ),
          _TopButton(
            label: 'LUKE',
            onPressed: () => onTap('Luke'),
            fg: fg,
            bg: selectedBookName == 'Luke' ? selectedBg : bg,
            showRightDivider: true,
          ),
          _TopButton(
            label: 'JOHN',
            onPressed: () => onTap('John'),
            fg: fg,
            bg: selectedBookName == 'John' ? selectedBg : bg,
          ),
        ],
      ),
      ),
    );
  }
}

class _TopButton extends StatelessWidget {
  const _TopButton({
    required this.label,
    required this.onPressed,
    required this.fg,
    required this.bg,
    this.showRightDivider = false,
  });

  final String label;
  final VoidCallback onPressed;
  final Color fg;
  final Color bg;
  final bool showRightDivider;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: showRightDivider
                ? BorderSide(color: Colors.black.withValues(alpha: 0.25), width: 1)
                : BorderSide.none,
          ),
        ),
        child: InkWell(
          onTap: onPressed,
          child: Container(
            height: _TopBookBar.barHeight,
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontWeight: FontWeight.w700,
                fontSize: 18,
                letterSpacing: 0.6,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomToolbar extends StatelessWidget {
  const _BottomToolbar({
    required this.mode,
    required this.largeText,
    required this.activeBookName,
    required this.onRedOnly,
    required this.onSearch,
    required this.onFontToggle,
    required this.onInfo,
  });

  final ReaderMode mode;
  final bool largeText;
  final String activeBookName;
  final VoidCallback onRedOnly;
  final VoidCallback onSearch;
  final VoidCallback onFontToggle;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).colorScheme.primary;
    final fg = Theme.of(context).colorScheme.onPrimary;
    const selectedBg = Color(0xFF2E7D32);
    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(color: Colors.black.withValues(alpha: 0.25), width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: _TopBookBar.barHeight,
          child: Row(
            children: [
              _BottomIcon(
                icon: null,
                label: null,
                selected: mode == ReaderMode.redOnly,
                onTap: onRedOnly,
                fg: fg,
                bg: mode == ReaderMode.redOnly ? selectedBg : bg,
                showRightDivider: true,
                overrideChild: Text(
                  'A',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: Colors.red.shade700,
                    height: 1,
                  ),
                ),
              ),
              _BottomIcon(
                icon: Icons.search,
                label: null,
                selected: mode == ReaderMode.search,
                onTap: onSearch,
                fg: fg,
                bg: mode == ReaderMode.search ? selectedBg : bg,
                showRightDivider: true,
              ),
              _BottomIcon(
                icon: Icons.text_fields,
                label: null,
                selected: largeText,
                onTap: onFontToggle,
                fg: fg,
                bg: largeText ? selectedBg : bg,
                showRightDivider: true,
              ),
              _BottomIcon(
                icon: Icons.info_outline,
                label: null,
                selected: false,
                onTap: onInfo,
                fg: fg,
                bg: bg,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomIcon extends StatelessWidget {
  const _BottomIcon({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    required this.fg,
    required this.bg,
    this.overrideChild,
    this.showRightDivider = false,
  });

  final IconData? icon;
  final String? label;
  final bool selected;
  final VoidCallback onTap;
  final Color fg;
  final Color bg;
  final Widget? overrideChild;
  final bool showRightDivider;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.amber.shade200 : fg;
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          border: Border(
            right: showRightDivider
                ? BorderSide(color: Colors.black.withValues(alpha: 0.25), width: 1)
                : BorderSide.none,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: _TopBookBar.barHeight,
            child: Center(
              child: overrideChild ??
                  Icon(
                    icon,
                    color: color,
                    size: 26,
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomAdBanner extends StatefulWidget {
  const _BottomAdBanner();

  @override
  State<_BottomAdBanner> createState() => _BottomAdBannerState();
}

class _BottomAdBannerState extends State<_BottomAdBanner> {
  static const _androidRealBannerId = 'ca-app-pub-9327215418607539/6106163405';
  static const _androidTestBannerId = 'ca-app-pub-3940256099942544/6300978111';

  BannerAd? _ad;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();

    final adUnitId = kReleaseMode ? _androidRealBannerId : _androidTestBannerId;
    final ad = BannerAd(
      adUnitId: adUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) return;
          setState(() {
            _loaded = true;
          });
        },
        onAdFailedToLoad: (ad, err) {
          ad.dispose();
        },
      ),
    );
    _ad = ad;
    unawaited(ad.load());
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox(height: 0);

    return SizedBox(
      height: ad.size.height.toDouble(),
      width: double.infinity,
      child: AdWidget(ad: ad),
    );
  }
}

class _BibleData {
  const _BibleData({
    required this.verses,
    required this.firstIndexByBookName,
    required this.allIndexByKey,
  });
  final List<BibleVerse> verses;
  final Map<String, int> firstIndexByBookName;
  final Map<VerseKey, int> allIndexByKey;
}

class _ReaderItem {
  const _ReaderItem._({this.verse, required this.isSeparator, this.allIndex});

  const _ReaderItem.separator() : this._(isSeparator: true);
  const _ReaderItem.verse(BibleVerse v, int allIndex)
      : this._(verse: v, isSeparator: false, allIndex: allIndex);

  final BibleVerse? verse;
  final bool isSeparator;
  final int? allIndex;
}

class VerseKey {
  const VerseKey({required this.book, required this.chapter, required this.verse});

  final int book;
  final int chapter;
  final int verse;

  @override
  bool operator ==(Object other) {
    return other is VerseKey &&
        other.book == book &&
        other.chapter == chapter &&
        other.verse == verse;
  }

  @override
  int get hashCode => Object.hash(book, chapter, verse);
}
