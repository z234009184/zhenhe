import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;
import 'package:json_path/json_path.dart';
import 'package:xml/xml.dart' as xml;
import 'package:xml/xpath.dart';

import 'reading_rule_exception.dart';
import 'reading_script_stub.dart'
    if (dart.library.ui) 'reading_script_evaluator.dart';
export 'reading_rule_exception.dart';

/// Legado 静态规则子集。不支持的脚本与宿主调用必须明确拒绝。
class ReadingRuleParser {
  ReadingRuleParser({
    this.book = const {},
    this.chapter = const {},
    this.page = 1,
    this.baseUrl = '',
  });

  final Map<String, Object?> book;
  final Map<String, Object?> chapter;
  final int page;
  final String baseUrl;

  static const maxInputLength = 2 * 1024 * 1024;

  void validate(String rule) {
    if (rule.isEmpty) return;
    if (rule.startsWith('@js:')) {
      validateReadingScript(rule.substring(4));
      return;
    }
    if (rule.startsWith('@regex:')) {
      final pattern = rule.substring(7);
      if (pattern.isEmpty || pattern.length > 2048) {
        throw const ReadingRuleException('列表正则为空或过长');
      }
      try {
        RegExp(pattern, dotAll: true);
      } on FormatException {
        throw const ReadingRuleException('列表正则格式无效');
      }
      return;
    }
    if (rule.length > 4096 ||
        RegExp(r'@js:|<js>|java\.', caseSensitive: false).hasMatch(rule)) {
      throw const ReadingRuleException('书源包含暂不支持的规则');
    }
    final parts = rule.split('##');
    if (parts.length > 3) {
      throw const ReadingRuleException('暂不支持此正则替换格式');
    }
    if (parts.length > 1) {
      try {
        RegExp(parts[1]);
      } on FormatException {
        throw const ReadingRuleException('书源正则格式无效');
      }
    }
    if (parts.first.contains('{{') || parts.first.contains('}}')) {
      final slots = RegExp(
        r'\{\{([^{}]+)\}\}',
      ).allMatches(parts.first).toList();
      if (slots.isEmpty ||
          slots.length > 16 ||
          parts.first
              .replaceAll(RegExp(r'\{\{[^{}]+\}\}'), '')
              .contains(RegExp(r'\{\{|\}\}'))) {
        throw const ReadingRuleException('书源模板格式无效');
      }
      for (final slot in slots) {
        validate(slot[1]!.trim());
      }
      return;
    }
    for (final part in _splitOutside(parts.first, '%%')) {
      final ordered = part.startsWith('-') ? part.substring(1) : part;
      for (final alternative in _splitOutside(ordered, '||')) {
        for (final expression in _splitOutside(alternative, '&&')) {
          if (_isJsonRule(expression)) {
            _compileJsonPath(expression);
            continue;
          }
          if (_isXPathRule(expression)) {
            _evaluateXPath(xml.XmlDocument.parse('<root/>'), expression);
            continue;
          }
          if (expression.isEmpty) throw const ReadingRuleException('书源规则为空');
          final steps = expression
              .replaceFirst(RegExp(r'^@css:'), '')
              .replaceFirst(RegExp(r'^@'), '')
              .split('@');
          for (var i = 0; i < steps.length; i++) {
            final step = steps[i];
            if (i == steps.length - 1 && _attributes.contains(step)) continue;
            _select(html.parse('<div></div>'), step);
          }
        }
      }
    }
  }

  List<String> _splitOutside(String input, String delimiter) {
    final parts = <String>[];
    var quote = '';
    var escaped = false;
    var depth = 0;
    var start = 0;
    for (var i = 0; i < input.length; i++) {
      final c = input[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (c == r'\') {
        escaped = true;
        continue;
      }
      if (quote.isNotEmpty) {
        if (c == quote) quote = '';
        continue;
      }
      if (c == '"' || c == "'") {
        quote = c;
        continue;
      }
      if (c == '(' || c == '[') {
        depth++;
        continue;
      }
      if (c == ')' || c == ']') {
        depth--;
        if (depth < 0) throw const ReadingRuleException('书源选择器括号无效');
        continue;
      }
      if (depth == 0 && input.startsWith(delimiter, i)) {
        parts.add(input.substring(start, i).trim());
        i += delimiter.length - 1;
        start = i + 1;
      }
    }
    if (quote.isNotEmpty || depth != 0) {
      throw const ReadingRuleException('书源选择器引号或括号无效');
    }
    parts.add(input.substring(start).trim());
    if (parts.any((p) => p.isEmpty)) {
      throw const ReadingRuleException('书源组合规则为空');
    }
    return parts;
  }

  static const _attributes = {
    'text',
    'textNodes',
    'html',
    'href',
    'src',
    'data-src',
    'data-original',
    'onclick',
    'content',
    'title',
    'alt',
    'value',
  };

  List<Object> elements(Object input, String rule) {
    validate(rule);
    if (rule.isEmpty) return [];
    if (rule.startsWith('@js:')) return _elementsSingle(input, rule);
    if (rule.startsWith('@regex:')) return _elementsSingle(input, rule);
    if (rule.contains('%%')) {
      final groups = _splitOutside(
        rule,
        '%%',
      ).map((part) => elements(input, part)).toList();
      final merged = <Object>[];
      final largest = groups.fold<int>(
        0,
        (length, group) => group.length > length ? group.length : length,
      );
      for (var index = 0; index < largest; index++) {
        for (final group in groups) {
          if (index < group.length) merged.add(group[index]);
        }
      }
      return merged.toSet().toList();
    }
    if (rule.contains('{{')) {
      throw const ReadingRuleException('列表规则不能包含模板');
    }
    if (rule.contains('##')) {
      throw const ReadingRuleException('列表规则不能包含文本替换');
    }
    final reversed = rule.startsWith('-');
    final expressionRule = reversed ? rule.substring(1) : rule;
    final found = <Object>[];
    final base = _isJsonRule(expressionRule) || _isXPathRule(expressionRule)
        ? input
        : _node(input);
    for (final alternative in _splitOutside(expressionRule, '||')) {
      final merged = <Object>[];
      for (final expression in _splitOutside(alternative, '&&')) {
        merged.addAll(_elementsSingle(base, expression));
      }
      if (merged.isNotEmpty) {
        found.addAll(merged);
        break;
      }
    }
    final ordered = found.toSet().toList();
    return reversed ? ordered.reversed.toList() : ordered;
  }

  List<Object> _elementsSingle(Object input, String rule) {
    if (rule.startsWith('@regex:')) {
      final body = switch (input) {
        String value => value,
        Element node => node.outerHtml,
        Document node => node.outerHtml,
        xml.XmlNode node => node.toXmlString(),
        _ => _node(input).toString(),
      };
      if (body.length > maxInputLength) {
        throw const ReadingRuleException('列表正则输入过大');
      }
      final pattern = RegExp(rule.substring(7), dotAll: true);
      final rows = <Object>[];
      for (final match in pattern.allMatches(body)) {
        if (match.group(0)!.isEmpty) {
          throw const ReadingRuleException('列表正则不能产生空匹配');
        }
        if (rows.length >= 1000) {
          throw const ReadingRuleException('列表正则结果过多');
        }
        rows.add([
          for (var index = 0; index <= match.groupCount; index++)
            match.group(index) ?? '',
        ]);
      }
      return rows;
    }
    if (rule.startsWith('@js:')) {
      try {
        final value = jsonDecode(_script(input, rule.substring(4)));
        if (value is List) return value.whereType<Object>().toList();
      } catch (error) {
        if (error is ReadingRuleException) rethrow;
      }
      throw const ReadingRuleException('书源列表脚本未返回数组');
    }
    if (_isJsonRule(rule)) return _json(input, rule);
    if (_isXPathRule(rule)) return _xpath(input, rule);
    var nodes = <Node>[_node(input)];
    for (final step
        in rule
            .replaceFirst(RegExp(r'^@css:'), '')
            .replaceFirst(RegExp(r'^@'), '')
            .split('@')) {
      nodes = nodes.expand((node) => _select(node, step)).toList();
    }
    return nodes;
  }

  String text(Object input, String rule) {
    validate(rule);
    if (rule.isEmpty) return '';
    if (rule.startsWith('@js:')) return _script(input, rule.substring(4));
    if (rule.contains('%%')) {
      final groups = _splitOutside(rule, '%%')
          .map(
            (part) => text(
              input,
              part,
            ).split('\n').where((v) => v.isNotEmpty).toList(),
          )
          .toList();
      final merged = <String>[];
      final largest = groups.fold<int>(
        0,
        (length, group) => group.length > length ? group.length : length,
      );
      for (var index = 0; index < largest; index++) {
        for (final group in groups) {
          if (index < group.length) merged.add(group[index]);
        }
      }
      return merged.join('\n');
    }
    final replace = rule.split('##');
    final expression = replace.first;
    String result;
    if (expression.contains('{{')) {
      result = expression.replaceAllMapped(
        RegExp(r'\{\{([^{}]+)\}\}'),
        (match) => text(input, match[1]!.trim()),
      );
    } else {
      result = '';
      for (final alternative in _splitOutside(expression, '||')) {
        final values = <String>[];
        for (final part in _splitOutside(alternative, '&&')) {
          final value = _textSingle(input, part);
          if (value.isNotEmpty && !values.contains(value)) values.add(value);
        }
        if (values.isNotEmpty) {
          result = values.join('\n');
          break;
        }
      }
    }
    if (replace.length > 1) {
      final replacement = replace.length == 3 ? replace[2] : '';
      result = result.replaceAllMapped(RegExp(replace[1]), (match) {
        return replacement.replaceAllMapped(RegExp(r'\$(\d+)'), (group) {
          final index = int.parse(group[1]!);
          return index <= match.groupCount ? match[index] ?? '' : '';
        });
      });
    }
    return result.trim();
  }

  String _textSingle(Object input, String expression) {
    if (expression.startsWith('@js:')) {
      return _script(input, expression.substring(4));
    }
    if (_isJsonRule(expression)) {
      return _json(input, expression).map((v) => v.toString()).join('\n');
    }
    if (_isXPathRule(expression)) {
      return _xpath(input, expression)
          .map(
            (node) => switch (node) {
              xml.XmlAttribute() => node.value,
              xml.XmlText() => node.value,
              _ => node.innerText,
            },
          )
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty)
          .join('\n');
    }
    final steps = expression
        .replaceFirst(RegExp(r'^@css:'), '')
        .replaceFirst(RegExp(r'^@'), '')
        .split('@');
    final attribute = _attributes.contains(steps.last)
        ? steps.removeLast()
        : 'text';
    var nodes = <Node>[_node(input)];
    for (final step in steps) {
      nodes = nodes.expand((node) => _select(node, step)).toList();
    }
    return nodes
        .map((node) {
          if (attribute == 'html') {
            return node is Element ? node.innerHtml : '';
          }
          if (attribute == 'text') return _plainText(node);
          if (attribute == 'textNodes') {
            return node.nodes
                .whereType<Text>()
                .map((v) => v.data.trim())
                .where((v) => v.isNotEmpty)
                .join('\n');
          }
          return node is Element ? node.attributes[attribute] ?? '' : '';
        })
        .where((value) => value.isNotEmpty)
        .join('\n');
  }

  String _script(Object input, String script) => evaluateReadingScript(
    script,
    result: switch (input) {
      Element node => node.outerHtml,
      Document node => node.outerHtml,
      Text node => node.data,
      Node node => node.toString(),
      xml.XmlNode node => node.toXmlString(),
      _ => input,
    },
    book: book,
    chapter: chapter,
    page: page,
    baseUrl: baseUrl,
  );

  Node _node(Object input) {
    if (input is Node) return input;
    if (input is xml.XmlNode) return html.parse(input.toXmlString());
    if (input is! String || input.length > maxInputLength) {
      throw const ReadingRuleException('页面格式不支持或内容过大');
    }
    return html.parse(input);
  }

  List<Node> _select(Node node, String expression) {
    if (expression.isEmpty) throw const ReadingRuleException('书源选择器为空');
    final groups = _splitOutside(expression, ',');
    if (groups.length > 1) {
      return groups.expand((group) => _select(node, group)).toSet().toList();
    }
    final pseudo = _firstPseudo(expression);
    if (pseudo != null) {
      final prefix = expression.substring(0, pseudo.start).trim();
      final suffix = expression.substring(pseudo.end);
      final found = prefix.isEmpty ? <Node>[node] : _selectPlain(node, prefix);
      return _afterPseudo(
        _filterPseudo(found, pseudo.name, pseudo.argument),
        suffix,
      );
    }
    return _selectPlain(node, expression);
  }

  List<Node> _filterPseudo(List<Node> found, String name, String argument) {
    switch (name) {
      case 'contains':
        final literal = argument.trim().replaceAll(
          RegExp(r'''^['"]|['"]$'''),
          '',
        );
        return found.where((n) => (n.text ?? '').contains(literal)).toList();
      case 'has':
        final nested = argument.trim();
        if (nested.isEmpty) throw const ReadingRuleException('书源 has 选择器为空');
        return found
            .where(
              (n) =>
                  ({'>', '+', '~'}.contains(nested[0])
                          ? _relative(n, nested)
                          : _select(n, nested))
                      .isNotEmpty,
            )
            .toList();
      case 'eq':
        final index = int.tryParse(argument.trim());
        if (index == null) throw const ReadingRuleException('书源位置选择器无效');
        final position = index < 0 ? found.length + index : index;
        return position < 0 || position >= found.length
            ? []
            : [found[position]];
      default:
        throw const ReadingRuleException('书源选择器暂不支持');
    }
  }

  List<Node> _afterPseudo(List<Node> found, String suffix) {
    if (suffix.trim().isEmpty) return found;
    if (suffix.startsWith(':')) {
      final next = _firstPseudo(suffix);
      if (next == null || next.start != 0) {
        throw const ReadingRuleException('书源组合伪类不支持');
      }
      return _afterPseudo(
        _filterPseudo(found, next.name, next.argument),
        suffix.substring(next.end),
      );
    }
    return found.expand((n) => _relative(n, suffix)).toList();
  }

  ({int start, int end, String name, String argument})? _firstPseudo(
    String input,
  ) {
    var quote = '';
    var bracket = 0;
    for (var i = 0; i < input.length; i++) {
      final char = input[i];
      if (quote.isNotEmpty) {
        if (char == quote && (i == 0 || input[i - 1] != r'\')) quote = '';
        continue;
      }
      if (char == '"' || char == "'") {
        quote = char;
        continue;
      }
      if (char == '[') {
        bracket++;
        continue;
      }
      if (char == ']') {
        bracket--;
        continue;
      }
      if (char != ':' || bracket != 0) continue;
      for (final name in ['contains', 'has', 'eq']) {
        if (!input.startsWith('$name(', i + 1)) continue;
        final start = i + name.length + 2;
        var depth = 1;
        var innerQuote = '';
        for (var j = start; j < input.length; j++) {
          final c = input[j];
          if (innerQuote.isNotEmpty) {
            if (c == innerQuote && input[j - 1] != r'\') innerQuote = '';
            continue;
          }
          if (c == '"' || c == "'") {
            innerQuote = c;
            continue;
          }
          if (c == '(') depth++;
          if (c == ')' && --depth == 0) {
            return (
              start: i,
              end: j + 1,
              name: name,
              argument: input.substring(start, j),
            );
          }
        }
        throw const ReadingRuleException('书源选择器括号无效');
      }
    }
    return null;
  }

  List<Node> _relative(Node node, String suffix) {
    final trimmed = suffix.trimLeft();
    if (trimmed.isEmpty) return [node];
    if (!{'>', '+', '~'}.contains(trimmed[0])) {
      return _select(node, trimmed);
    }
    if (node is! Element) return [];
    final op = trimmed[0];
    final rest = trimmed.substring(1).trimLeft();
    final match = RegExp(r'^([^\s>+~]+)(.*)$').firstMatch(rest);
    if (match == null) throw const ReadingRuleException('书源兄弟选择器无效');
    final selector = match[1]!;
    final remaining = match[2]!;
    final parent = node.parent;
    if (parent == null) return [];
    final siblings = parent.children;
    final index = siblings.indexOf(node);
    final candidates = op == '>'
        ? node.children
        : op == '+'
        ? siblings.skip(index + 1).take(1).toList()
        : siblings.skip(index + 1).toList();
    final matches = (op == '>' ? node : parent)
        .querySelectorAll(selector)
        .toSet();
    final found = candidates.where(matches.contains).cast<Node>().toList();
    if (remaining.trim().isEmpty) return found;
    return found.expand((n) => _relative(n, remaining)).toList();
  }

  List<Node> _selectPlain(Node node, String expression) {
    var selector = expression;
    int? index;
    int? excludedIndex;
    final indexed = RegExp(r'^(.*)\.(-?\d+)$').firstMatch(selector);
    if (indexed != null) {
      selector = indexed[1]!;
      index = int.parse(indexed[2]!);
    }
    final excluded = RegExp(r'^(.*)!(-?\d+)$').firstMatch(selector);
    if (excluded != null) {
      selector = excluded[1]!;
      excludedIndex = int.parse(excluded[2]!);
    }
    if (selector.startsWith('class.')) {
      selector =
          '.${selector.substring(6).trim().split(RegExp(r'\s+')).join('.')}';
    }
    if (selector.startsWith('id.')) selector = '#${selector.substring(3)}';
    if (selector.startsWith('tag.')) selector = selector.substring(4);
    List<Node> found;
    try {
      found = node is Document
          ? node.querySelectorAll(selector)
          : node is Element
          ? node.querySelectorAll(selector)
          : [];
    } catch (_) {
      throw const ReadingRuleException('书源选择器格式无效或暂不支持');
    }
    if (excludedIndex != null) {
      final position = excludedIndex < 0
          ? found.length + excludedIndex
          : excludedIndex;
      return [
        for (var i = 0; i < found.length; i++)
          if (i != position) found[i],
      ];
    }
    if (index == null) return found;
    final position = index < 0 ? found.length + index : index;
    return position < 0 || position >= found.length ? [] : [found[position]];
  }

  List<Object> _json(Object input, String path) {
    Object? value = input;
    if (input is String) {
      if (input.length > maxInputLength) {
        throw const ReadingRuleException('内容过大');
      }
      try {
        value = jsonDecode(input);
      } on FormatException {
        throw const ReadingRuleException('响应不是有效 JSON');
      }
    }
    try {
      return _compileJsonPath(path).read(value).expand<Object>((match) {
        final item = match.value;
        if (item is List) return item.whereType<Object>();
        return item == null ? const <Object>[] : [item];
      }).toList();
    } catch (_) {
      throw const ReadingRuleException('JSON 路径求值失败');
    }
  }

  bool _isJsonRule(String rule) =>
      rule.startsWith(r'$') || rule.toLowerCase().startsWith('@json:');

  JsonPath _compileJsonPath(String rule) {
    final path = rule.toLowerCase().startsWith('@json:')
        ? rule.substring(6)
        : rule;
    try {
      return JsonPath(path);
    } catch (_) {
      throw const ReadingRuleException('JSON 路径格式无效或暂不支持');
    }
  }

  bool _isXPathRule(String rule) =>
      rule.toLowerCase().startsWith('@xpath:') ||
      rule.startsWith('//') ||
      rule.startsWith('./');

  List<xml.XmlNode> _xpath(Object input, String rule) {
    final node = input is xml.XmlNode ? input : _htmlToXml(_node(input));
    return _evaluateXPath(node, rule);
  }

  List<xml.XmlNode> _evaluateXPath(xml.XmlNode node, String rule) {
    final path = rule.toLowerCase().startsWith('@xpath:')
        ? rule.substring(7)
        : rule;
    try {
      // 固定 xml 6.6.1 并由样本测试覆盖其仍标注为 experimental 的 XPath API。
      // ignore: experimental_member_use
      return node.xpath(path).toList();
    } catch (_) {
      throw const ReadingRuleException('XPath 格式无效或暂不支持');
    }
  }

  xml.XmlDocument _htmlToXml(Node node) {
    final builder = xml.XmlBuilder();
    void append(Node current) {
      if (current is Text) {
        builder.text(current.data);
      } else if (current is Element) {
        final name = current.localName ?? 'div';
        if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_.-]*$').hasMatch(name)) return;
        final attributes = <String, String>{};
        for (final entry in current.attributes.entries) {
          final key = entry.key.toString();
          if (RegExp(r'^[A-Za-z_][A-Za-z0-9_.-]*$').hasMatch(key)) {
            attributes[key] = entry.value;
          }
        }
        builder.element(
          name,
          attributes: attributes,
          nest: () {
            for (final child in current.nodes) {
              append(child);
            }
          },
        );
      } else {
        for (final child in current.nodes) {
          append(child);
        }
      }
    }

    try {
      builder.element('root', nest: () => append(node));
      return builder.buildDocument();
    } catch (_) {
      throw const ReadingRuleException('HTML 无法转换为 XPath 节点');
    }
  }

  String _plainText(Node node) {
    final buffer = StringBuffer();
    void visit(Node n) {
      if (n is Text) {
        buffer.write(n.data);
        return;
      }
      if (n is Element &&
          {'script', 'style', 'noscript'}.contains(n.localName)) {
        return;
      }
      final block =
          n is Element &&
          {'p', 'div', 'br', 'li', 'h1', 'h2', 'section'}.contains(n.localName);
      if (block) buffer.write('\n');
      for (final child in n.nodes) {
        visit(child);
      }
      if (block) buffer.write('\n');
    }

    visit(node);
    return buffer
        .toString()
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .join('\n');
  }
}
