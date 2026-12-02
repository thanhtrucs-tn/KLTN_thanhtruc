import 'package:flutter/material.dart';
import '../../../theme/app_colors.dart';

/// Hiển thị câu trả lời của trợ lý AI có định dạng.
///
/// Chỉ hỗ trợ đúng phần markdown mà chatbot hay dùng, không cần thư viện ngoài:
/// - `**chữ đậm**` (hoặc `__chữ đậm__`)
/// - `==phần quan trọng==` : in ĐỎ để người dùng chú ý (quy ước riêng của SOS Care,
///   prompt hệ thống ở backend dặn AI chỉ dùng cho cảnh báo, việc phải làm ngay, số liệu then chốt)
/// - danh sách đánh số `1. ` / `1) ` và gạch đầu dòng `- ` / `* ` / `• `
/// - tiêu đề `# ...` hoặc một dòng chỉ có chữ đậm
/// Ký hiệu nào không hiểu thì bỏ đi, không để lộ dấu `**`, `#`, `` ` `` ra màn hình.
class ChatMarkdown extends StatelessWidget {
  final String text;
  final TextStyle? style;

  const ChatMarkdown(this.text, {super.key, this.style});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = (style ?? DefaultTextStyle.of(context).style).copyWith(
      fontSize: 15,
      height: 1.45,
    );
    final palette = _Palette(
      base: base,
      strong: isDark ? AppColors.white : AppColors.ink900,
      muted: AppColors.mutedText(isDark),
      danger: AppColors.dangerText(isDark),
    );

    final blocks = _parseBlocks(text);
    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      if (i > 0) children.add(SizedBox(height: _gapBefore(blocks[i - 1], b)));
      children.add(_buildBlock(b, palette));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  // Các mục trong cùng một danh sách đứng gần nhau hơn khoảng cách giữa hai đoạn văn,
  // để mắt thấy rõ đâu là một nhóm.
  double _gapBefore(_Block prev, _Block next) {
    final sameList =
        prev.kind == next.kind &&
        (next.kind == _Kind.ordered || next.kind == _Kind.bullet);
    if (sameList) return 8;
    if (next.kind == _Kind.heading) return 14;
    return 10;
  }

  Widget _buildBlock(_Block b, _Palette p) {
    switch (b.kind) {
      case _Kind.heading:
        return Text.rich(
          TextSpan(children: _inline(b.text, p, forceBold: true)),
          style: p.base.copyWith(color: p.strong, fontWeight: FontWeight.w700),
        );
      case _Kind.ordered:
      case _Kind.bullet:
        final isOrdered = b.kind == _Kind.ordered;
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              child: Text(
                isOrdered ? '${b.number}.' : '•',
                style: p.base.copyWith(
                  color: p.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(
              child: Text.rich(
                TextSpan(children: _inline(b.text, p)),
                style: p.base,
              ),
            ),
          ],
        );
      case _Kind.paragraph:
        return Text.rich(TextSpan(children: _inline(b.text, p)), style: p.base);
    }
  }

  /// Tách `**đậm**` và `==đỏ==` thành các đoạn chữ có kiểu riêng.
  List<InlineSpan> _inline(
    String source,
    _Palette p, {
    bool forceBold = false,
  }) {
    final spans = <InlineSpan>[];
    final marker = RegExp(r'\*\*|__|==');
    var bold = false;
    var red = false;
    var start = 0;

    void flush(int end) {
      if (end <= start) return;
      final chunk = source.substring(start, end);
      final isBold = bold || forceBold;
      spans.add(
        TextSpan(
          text: chunk,
          style: TextStyle(
            color: red ? p.danger : (isBold ? p.strong : null),
            fontWeight: red
                ? FontWeight.w700
                : (isBold ? FontWeight.w600 : null),
          ),
        ),
      );
    }

    for (final m in marker.allMatches(source)) {
      flush(m.start);
      if (m[0] == '==') {
        red = !red;
      } else {
        bold = !bold;
      }
      start = m.end;
    }
    flush(source.length);
    return spans;
  }
}

class _Palette {
  final TextStyle base;
  final Color strong;
  final Color muted;
  final Color danger;
  const _Palette({
    required this.base,
    required this.strong,
    required this.muted,
    required this.danger,
  });
}

enum _Kind { paragraph, heading, ordered, bullet }

class _Block {
  final _Kind kind;
  String text;
  final int number;
  _Block(this.kind, this.text, {this.number = 0});
}

final _orderedRe = RegExp(r'^\s*(\d{1,2})[.)]\s+(.*)$');
final _bulletRe = RegExp(r'^\s*[-*•+]\s+(.*)$');
final _headingRe = RegExp(r'^\s*#{1,6}\s+(.*)$');
final _boldLineRe = RegExp(r'^\s*\*\*([^*]+)\*\*\s*:?\s*$');
final _ruleRe = RegExp(r'^\s*([-*_])\1{2,}\s*$');

List<_Block> _parseBlocks(String raw) {
  final lines = _splitInlineLists(raw.replaceAll('\r\n', '\n'))
      .split('\n')
      .map((l) => l.replaceAll('`', '').replaceFirst(RegExp(r'^\s*>\s?'), ''))
      .toList();

  final blocks = <_Block>[];
  _Block? current; // khối đang gom dòng (đoạn văn hoặc mục danh sách)

  for (final line in lines) {
    if (line.trim().isEmpty || _ruleRe.hasMatch(line)) {
      current = null;
      continue;
    }

    final heading = _headingRe.firstMatch(line) ?? _boldLineRe.firstMatch(line);
    final ordered = _orderedRe.firstMatch(line);
    final bullet = ordered == null ? _bulletRe.firstMatch(line) : null;

    if (heading != null) {
      blocks.add(
        _Block(_Kind.heading, heading[1]!.replaceAll('**', '').trim()),
      );
      current = null;
    } else if (ordered != null) {
      current = _Block(
        _Kind.ordered,
        ordered[2]!.trim(),
        number: int.parse(ordered[1]!),
      );
      blocks.add(current);
    } else if (bullet != null) {
      current = _Block(_Kind.bullet, bullet[1]!.trim());
      blocks.add(current);
    } else if (current != null) {
      // Dòng tiếp theo của cùng một đoạn/mục: nối vào, giữ xuống dòng như AI viết
      current.text = '${current.text}\n${line.trim()}';
    } else {
      current = _Block(_Kind.paragraph, line.trim());
      blocks.add(current);
    }
  }
  return blocks;
}

/// AI đôi khi viết cả danh sách trên một dòng: "Bạn nên: 1. Gọi 115 2. Đỡ nằm nghiêng 3. ...".
/// Chỉ tách khi thấy đủ số thứ tự liên tiếp từ 1, tránh cắt nhầm câu có số như "uống 2. lần".
String _splitInlineLists(String text) {
  return text
      .split('\n')
      .map((line) {
        final first = RegExp(r'(^|\s)1[.)]\s').firstMatch(line);
        if (first == null) return line;
        var out = line;
        var n = 2;
        while (true) {
          final re = RegExp('(\\S)\\s+($n[.)]\\s)');
          final m = re.firstMatch(out.substring(first.end));
          if (m == null) break;
          final at = first.end + m.start;
          out =
              '${out.substring(0, at)}${m[1]}\n${m[2]}${out.substring(at + m[0]!.length)}';
          n++;
        }
        if (n == 2) {
          return line; // chỉ có "1." đứng một mình: không phải danh sách viết liền
        }
        // Đưa mục 1 xuống dòng riêng nếu nó nằm sau câu dẫn
        return out.replaceFirstMapped(
          RegExp(r'(\S)\s+(1[.)]\s)'),
          (m) => '${m[1]}\n${m[2]}',
        );
      })
      .join('\n');
}
