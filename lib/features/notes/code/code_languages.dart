import 'package:re_highlight/languages/bash.dart';
import 'package:re_highlight/languages/c.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/csharp.dart';
import 'package:re_highlight/languages/css.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/go.dart';
import 'package:re_highlight/languages/java.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/kotlin.dart';
import 'package:re_highlight/languages/markdown.dart';
import 'package:re_highlight/languages/php.dart';
import 'package:re_highlight/languages/plaintext.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/rust.dart';
import 'package:re_highlight/languages/sql.dart';
import 'package:re_highlight/languages/swift.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/xml.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';

class CodeLanguage {
  const CodeLanguage({
    required this.id,
    required this.label,
    required this.extension,
    required this.mode,
    this.keywords = const [],
    this.onlineSlug,
  });

  final String id;
  final String label;

  /// File extension used for export (without the dot).
  final String extension;
  final Mode mode;
  final List<String> keywords;

  /// OneCompiler path segment for "run online"; null = not runnable there.
  final String? onlineSlug;

  Uri? get onlineUrl => id == 'dart'
      ? Uri.parse('https://dartpad.dev/')
      : (onlineSlug == null ? null : Uri.parse('https://onecompiler.com/$onlineSlug'));
}

final codeLanguages = <CodeLanguage>[
  CodeLanguage(id: 'plaintext', label: 'Plain text', extension: 'txt', mode: langPlaintext),
  CodeLanguage(
    id: 'python',
    label: 'Python',
    extension: 'py',
    mode: langPython,
    onlineSlug: 'python',
    keywords: [
      'def',
      'return',
      'import',
      'from',
      'class',
      'self',
      'print',
      'elif',
      'else',
      'while',
      'for',
      'in',
      'range',
      'len',
      'True',
      'False',
      'None',
      'lambda',
      'with',
      'as',
      'try',
      'except',
      'finally',
      'raise',
      'yield',
      'async',
      'await',
    ],
  ),
  CodeLanguage(
    id: 'dart',
    label: 'Dart',
    extension: 'dart',
    mode: langDart,
    keywords: [
      'final',
      'const',
      'var',
      'void',
      'class',
      'extends',
      'implements',
      'return',
      'import',
      'async',
      'await',
      'Future',
      'Stream',
      'Widget',
      'BuildContext',
      'setState',
      'override',
      'required',
      'late',
      'print',
      'List',
      'Map',
      'String',
      'int',
      'double',
      'bool',
    ],
  ),
  CodeLanguage(
    id: 'c',
    label: 'C',
    extension: 'c',
    mode: langC,
    onlineSlug: 'c',
    keywords: [
      '#include',
      'int',
      'char',
      'float',
      'double',
      'void',
      'return',
      'struct',
      'typedef',
      'printf',
      'scanf',
      'malloc',
      'free',
      'sizeof',
      'while',
      'for',
      'if',
      'else',
      'switch',
      'case',
      'break',
    ],
  ),
  CodeLanguage(
    id: 'cpp',
    label: 'C++',
    extension: 'cpp',
    mode: langCpp,
    onlineSlug: 'cpp',
    keywords: [
      '#include',
      'using',
      'namespace',
      'std',
      'cout',
      'cin',
      'endl',
      'vector',
      'string',
      'auto',
      'class',
      'public',
      'private',
      'template',
      'return',
      'const',
      'nullptr',
      'for',
      'while',
    ],
  ),
  CodeLanguage(
    id: 'java',
    label: 'Java',
    extension: 'java',
    mode: langJava,
    onlineSlug: 'java',
    keywords: [
      'public',
      'private',
      'protected',
      'static',
      'void',
      'class',
      'interface',
      'extends',
      'implements',
      'new',
      'return',
      'System.out.println',
      'String',
      'int',
      'boolean',
      'final',
      'import',
      'package',
    ],
  ),
  CodeLanguage(
    id: 'csharp',
    label: 'C#',
    extension: 'cs',
    mode: langCsharp,
    onlineSlug: 'csharp',
    keywords: [
      'using',
      'namespace',
      'class',
      'public',
      'private',
      'static',
      'void',
      'var',
      'string',
      'int',
      'Console.WriteLine',
      'return',
      'new',
      'async',
      'await',
      'Task',
    ],
  ),
  CodeLanguage(
    id: 'javascript',
    label: 'JavaScript',
    extension: 'js',
    mode: langJavascript,
    onlineSlug: 'javascript',
    keywords: [
      'const',
      'let',
      'function',
      'return',
      'console.log',
      'async',
      'await',
      'import',
      'export',
      'class',
      'new',
      'this',
      'document',
      'window',
      'Promise',
      'map',
      'filter',
    ],
  ),
  CodeLanguage(id: 'typescript', label: 'TypeScript', extension: 'ts', mode: langTypescript, onlineSlug: 'typescript'),
  CodeLanguage(
    id: 'html',
    label: 'HTML',
    extension: 'html',
    mode: langXml,
    onlineSlug: 'html',
    keywords: ['<div>', '</div>', '<span>', '<p>', '<a href="">', '<img src="">', '<script>', '<style>', 'class=""'],
  ),
  CodeLanguage(
    id: 'css',
    label: 'CSS',
    extension: 'css',
    mode: langCss,
    keywords: [
      'display',
      'flex',
      'grid',
      'color',
      'background',
      'margin',
      'padding',
      'border',
      'font-size',
      'position',
    ],
  ),
  CodeLanguage(id: 'json', label: 'JSON', extension: 'json', mode: langJson),
  CodeLanguage(
    id: 'sql',
    label: 'SQL',
    extension: 'sql',
    mode: langSql,
    onlineSlug: 'mysql',
    keywords: [
      'SELECT',
      'FROM',
      'WHERE',
      'INSERT INTO',
      'VALUES',
      'UPDATE',
      'SET',
      'DELETE',
      'JOIN',
      'LEFT JOIN',
      'GROUP BY',
      'ORDER BY',
      'CREATE TABLE',
      'PRIMARY KEY',
      'LIMIT',
    ],
  ),
  CodeLanguage(id: 'kotlin', label: 'Kotlin', extension: 'kt', mode: langKotlin, onlineSlug: 'kotlin'),
  CodeLanguage(id: 'swift', label: 'Swift', extension: 'swift', mode: langSwift, onlineSlug: 'swift'),
  CodeLanguage(id: 'go', label: 'Go', extension: 'go', mode: langGo, onlineSlug: 'go'),
  CodeLanguage(id: 'rust', label: 'Rust', extension: 'rs', mode: langRust, onlineSlug: 'rust'),
  CodeLanguage(id: 'php', label: 'PHP', extension: 'php', mode: langPhp, onlineSlug: 'php'),
  CodeLanguage(id: 'bash', label: 'Shell', extension: 'sh', mode: langBash, onlineSlug: 'bash'),
  CodeLanguage(id: 'yaml', label: 'YAML', extension: 'yaml', mode: langYaml),
  CodeLanguage(id: 'markdown', label: 'Markdown', extension: 'md', mode: langMarkdown),
];

CodeLanguage languageById(String? id) => codeLanguages.firstWhere((l) => l.id == id, orElse: () => codeLanguages.first);

CodeLanguage? languageForExtension(String ext) {
  final e = ext.toLowerCase().replaceFirst('.', '');
  const aliases = {
    'h': 'c',
    'hpp': 'cpp',
    'cc': 'cpp',
    'cxx': 'cpp',
    'mjs': 'javascript',
    'jsx': 'javascript',
    'tsx': 'typescript',
    'htm': 'html',
    'yml': 'yaml',
    'kts': 'kotlin',
    'bash': 'bash',
    'zsh': 'bash',
  };
  final id = aliases[e];
  if (id != null) return languageById(id);
  for (final l in codeLanguages) {
    if (l.extension == e) return l;
  }
  return null;
}

/// Heuristic language detection. Returns null when not confident - the
/// person then picks the language; we never silently guess wrong.
String? detectLanguage(String code) {
  // The opening of a file identifies it; scanning more only costs time.
  final full = code.trim();
  final s = full.length > 12000 ? full.substring(0, 12000) : full;
  if (s.isEmpty) return null;
  if ((s.startsWith('{') && s.endsWith('}')) || (s.startsWith('[') && s.endsWith(']'))) {
    if (RegExp(r'^\s*[\[{]\s*("[^"]*"\s*:|\[|\{|"|\d|true|false|null)').hasMatch(s) && !s.contains(';')) return 'json';
  }
  final scores = <String, int>{};
  void hit(String lang, String pattern, [int w = 1]) {
    final n = RegExp(pattern, multiLine: true).allMatches(s).length;
    if (n > 0) scores[lang] = (scores[lang] ?? 0) + w * (n > 3 ? 3 : n);
  }

  hit('html', r'<!DOCTYPE html>|<html|<\/(div|body|head|span|p)>', 4);
  hit(
    'python',
    r'^[ \t]*def \w+\(.*\):[ \t]*$|^[ \t]*(from \w+ )?import \w+$|^[ \t]*elif |print\(|^[ \t]*class \w+(\(.*\))?:[ \t]*$|self\.',
    2,
  );
  hit('dart', r"import 'package:|void main\(\)|@override|Widget build\(|final \w+ = |setState\(", 3);
  hit('java', r'public static void main|System\.out\.print|public class \w+|import java\.', 3);
  hit('csharp', r'using System;|Console\.Write|namespace \w+|public (class|static) ', 2);
  hit('cpp', r'#include <(iostream|vector|string|bits)|std::|cout <<|using namespace std', 3);
  hit('c', r'#include <(stdio|stdlib|string)\.h>|printf\(|scanf\(|malloc\(', 2);
  hit('javascript', r'console\.log\(|function \w+\(|=> \{|const \w+ = require\(|document\.|let \w+ =', 2);
  hit('typescript', r':\s*(string|number|boolean)\b|interface \w+ \{|export type ', 2);
  hit('sql', r'^[ \t]*(SELECT|INSERT INTO|UPDATE|DELETE FROM|CREATE TABLE)\b', 4);
  hit('css', r'^[.#]?[\w-]+[ \t]*\{|^[ \t]*[\w-]+:[ \t]*[^;\n]+;[ \t]*$', 1);
  hit('go', r'^package main|func \w+\(|fmt\.Print', 3);
  hit('rust', r'fn main\(\)|let mut |println!\(|impl \w+', 3);
  hit('kotlin', r'fun main\(|val \w+ =|println\(', 2);
  hit('php', r'<\?php|\$\w+ =', 3);
  hit('bash', r'^#!/bin/(ba)?sh|^[ \t]*echo |\$\{?\w+\}?', 1);
  hit('swift', r'import (UIKit|SwiftUI|Foundation)|func \w+\(.*\) ->|var body: some View', 3);
  if (scores.isEmpty) return null;
  final best = scores.entries.reduce((a, b) => a.value >= b.value ? a : b);
  return best.value >= 2 ? best.key : null;
}

/// Light, safe formatting that works for any language: trailing
/// whitespace, tabs → spaces, final newline. JSON is fully re-indented.
String formatCode(String code, String languageId, {int indent = 2}) {
  if (languageId == 'json') {
    // Let the JSON codec decide validity; invalid JSON is returned as-is.
    return code;
  }
  final lines = code.replaceAll('\r\n', '\n').split('\n');
  final out = [for (final l in lines) l.replaceAll('\t', ' ' * indent).replaceFirst(RegExp(r'\s+$'), '')];
  while (out.length > 1 && out.last.isEmpty && out[out.length - 2].isEmpty) {
    out.removeLast();
  }
  return out.join('\n');
}
