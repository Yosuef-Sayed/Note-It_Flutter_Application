import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// The app's own drawings: cut paper around the shapes of the logo, the bowl
/// of the letter noon and the square note that falls into it. They take
/// their colours from the theme and the accent.
enum Illustration {
  notes,
  tasks,
  routines,
  files,
  search,
  models,
  trash,
  calendar,
  sync,
  voice,
  scan,
  cards,
  counter,
  alarm,
  folders,
  privacy,
  archive,
  reminders,
}

/// The note falls into place once when the drawing appears, then everything
/// rests.
class IllustrationView extends StatelessWidget {
  const IllustrationView(this.kind, {super.key, this.size = 160});
  final Illustration kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final still = MediaQuery.disableAnimationsOf(context);
    final (base, note) = _drawings[kind]!;
    Widget layer(String body) => SvgPicture.string(paint(body, t), width: size, height: size);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            layer(base),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: still ? 1 : 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: const Interval(0.2, 1, curve: Curves.bounceOut),
              builder: (_, v, child) => Transform.translate(
                offset: Offset(0, -size * 0.3 * (1 - v)),
                child: Opacity(opacity: (v * 3).clamp(0, 1), child: child),
              ),
              child: layer(note),
            ),
          ],
        ),
      ),
    );
  }

  static String paint(String body, NoteItTokens t) {
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final colors = {
      'accent': t.accent,
      'deep': Color.lerp(t.accent, t.isDark ? AppColors.night : AppColors.ink, 0.42)!,
      'tint': Color.lerp(t.paper, t.accent, t.isDark ? 0.16 : 0.11)!,
      'sheet': t.isDark ? const Color(0xFFECE9F8) : Colors.white,
      'back': Color.lerp(t.isDark ? const Color(0xFFECE9F8) : Colors.white, t.accent, 0.26)!,
      'rule': const Color(0xFFCFCAE4),
      'ink': t.isDark ? const Color(0xFF3A3358) : AppColors.ink,
      'sun': AppColors.sun,
    };
    var svg =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" fill="none" stroke-linecap="round" stroke-linejoin="round">$body</svg>';
    for (final MapEntry(:key, :value) in colors.entries) {
      svg = svg.replaceAll('{$key}', hex(value));
    }
    return svg;
  }
}

const _noon =
    'M12 47.5C16 41.5 24 37.5 33 37C30.5 56.5 37 66 51.5 66C66 66 72 56.5 71.3 40C71 34 69.8 28.5 67.8 23L78.5 20L87 28.8C89.2 37 89.2 46 87.6 53.5C83.3 75.5 69.5 88 49.5 88C26.5 88 12 73.5 12 47.5Z';
const _blob = '<path d="M102 16C148 10 186 44 186 96S152 184 102 186S14 152 14 102S58 22 102 16Z" fill="{tint}"/>';

/// A square note standing on its corner, with its centre at the origin.
const _note = '<rect x="-15" y="-15" width="30" height="30" rx="4.5" transform="rotate(45)" fill="{sun}"/>';

/// What rests, and the note that falls.
const _drawings = <Illustration, (String, String)>{
  Illustration.notes: (
    '''$_blob
<rect x="58" y="50" width="60" height="98" rx="7" transform="rotate(-10 88 93)" fill="{back}"/>
<g transform="rotate(7 114 90)"><rect x="82" y="42" width="60" height="112" rx="7" fill="{sheet}"/><path d="M94 60H134M94 74H126M94 88H132" stroke="{rule}" stroke-width="5"/></g>
<g transform="translate(34 55) scale(1.3)"><path d="$_noon" fill="{accent}"/></g>''',
    '<g transform="translate(62 44)">$_note</g>',
  ),
  Illustration.tasks: (
    '''$_blob
<rect x="50" y="36" width="92" height="122" rx="10" fill="{sheet}"/>
<path d="M84 66H124M84 94H118M84 122H108" stroke="{rule}" stroke-width="6"/>
<rect x="61" y="58" width="15" height="15" rx="4" fill="{accent}"/><path d="M65 65.500L68 68.500L72.500 62.500" stroke="{sheet}" stroke-width="3"/>
<rect x="61" y="86" width="15" height="15" rx="4" fill="{accent}"/><path d="M65 93.500L68 96.500L72.500 90.500" stroke="{sheet}" stroke-width="3"/>
<rect x="62.500" y="115.500" width="12" height="12" rx="3" stroke="{rule}" stroke-width="3"/>
<path d="M100 134L116 122L128 138C136 116 150 100 170 88L174 103C156 116 144 136 136 162H124C118 151 110 142 100 134Z" fill="{accent}"/>''',
    '<g transform="translate(144 46)">$_note</g>',
  ),
  Illustration.routines: (
    '''$_blob
<circle cx="100" cy="102" r="56" fill="{sheet}"/>
<path d="M100 56A46 46 0 1 1 57 85" stroke="{accent}" stroke-width="16" stroke-linecap="butt"/>
<path d="M36 90L62 62L76 97Z" fill="{accent}"/>
<path d="M100 148A46 46 0 0 1 60 125" stroke="{deep}" stroke-width="16" stroke-linecap="butt"/>''',
    '<g transform="translate(100 102)">$_note</g>',
  ),
  Illustration.files: (
    '''$_blob
<path d="M40 66A9 9 0 0 1 49 57H80L92 70H151A9 9 0 0 1 160 79V142A10 10 0 0 1 150 152H50A10 10 0 0 1 40 142Z" fill="{deep}"/>
<rect x="60" y="48" width="58" height="80" rx="6" transform="rotate(-6 89 88)" fill="{back}"/>
<g transform="rotate(5 118 90)"><rect x="90" y="52" width="58" height="78" rx="6" fill="{sheet}"/><path d="M101 69H137M101 82H130" stroke="{rule}" stroke-width="5"/></g>
<path d="M34 100C34 95 38 91 43 91C58 91 62 106 100 106S142 91 157 91C162 91 166 95 166 100L160 148A10 10 0 0 1 150 157H50A10 10 0 0 1 40 148Z" fill="{accent}"/>''',
    '<g transform="translate(76 50)">$_note</g>',
  ),
  Illustration.search: (
    '''$_blob
<path d="M124 122L160 158" stroke="{deep}" stroke-width="18"/>
<circle cx="90" cy="88" r="46" fill="{sheet}" stroke="{accent}" stroke-width="14"/>
<path d="M66 104H114M74 117H104" stroke="{rule}" stroke-width="5"/>''',
    '<g transform="translate(90 77)">$_note</g>',
  ),
  Illustration.models: (
    '''$_blob
<path d="M76 40V56M100 40V56M124 40V56M76 148V164M100 148V164M124 148V164M38 78H54M38 102H54M38 126H54M146 78H162M146 102H162M146 126H162" stroke="{deep}" stroke-width="7"/>
<rect x="50" y="52" width="100" height="100" rx="24" fill="{accent}"/>
<g transform="translate(62 65) scale(.76)"><path d="$_noon" fill="{sheet}"/></g>''',
    '<g transform="translate(100 87) scale(.63)">$_note</g>',
  ),
  Illustration.trash: (
    '''$_blob
<path d="M58 74H142L133 152A11 11 0 0 1 122 162H78A11 11 0 0 1 67 152Z" fill="{accent}"/>
<path d="M84 92L87 142M116 92L113 142M100 92V142" stroke="{deep}" stroke-width="6"/>
<g transform="rotate(-9 100 60)"><rect x="50" y="56" width="100" height="14" rx="7" fill="{deep}"/><path d="M86 56C86 46 90 44 100 44S114 46 114 56" stroke="{deep}" stroke-width="7"/></g>''',
    '<g transform="translate(152 40) scale(.8)">$_note</g>',
  ),
  Illustration.calendar: (
    '''$_blob
<rect x="42" y="46" width="116" height="112" rx="14" fill="{sheet}"/>
<path d="M42 78V60A14 14 0 0 1 56 46H144A14 14 0 0 1 158 60V78Z" fill="{accent}"/>
<path d="M72 36V54M128 36V54" stroke="{deep}" stroke-width="8"/>
<path d="M64 96H65M88 96H89M112 96H113M136 96H137M64 118H65M136 118H137M64 140H65M88 140H89M112 140H113" stroke="{rule}" stroke-width="11"/>
<path d="M88 118H89" stroke="{accent}" stroke-width="11"/>''',
    '<g transform="translate(113 118) scale(.72)">$_note</g>',
  ),
  Illustration.sync: (
    '''$_blob
<path d="M62 140A30 30 0 0 1 58 80.500A44 44 0 0 1 142 72A34 34 0 0 1 140 140Z" fill="{sheet}"/>
<path d="M78 104A24 24 0 0 1 118 90M122 114A24 24 0 0 1 82 128" stroke="{accent}" stroke-width="11" stroke-linecap="butt"/>
<path d="M112 74L132 92L106 101Z" fill="{accent}"/><path d="M88 144L68 126L94 117Z" fill="{accent}"/>''',
    '<g transform="translate(100 109) scale(.55)">$_note</g>',
  ),
  Illustration.voice: (
    '''$_blob
<rect x="79" y="34" width="42" height="80" rx="21" fill="{deep}"/>
<path d="M90 58H110M90 72H110M90 86H110" stroke="{back}" stroke-width="5"/>
<path d="M100 134V160M78 163H122" stroke="{deep}" stroke-width="9"/>
<path d="M52 88C57 82 63 80 68 80C67 106 80 119 100 119S132 106 131 78L128 66L139 62L149 72C153 114 132 140 100 140S50 118 52 88Z" fill="{accent}"/>''',
    '<g transform="translate(150 40) scale(.8)">$_note</g>',
  ),
  Illustration.scan: (
    '''$_blob
<rect x="62" y="44" width="76" height="112" rx="8" fill="{sheet}"/>
<path d="M76 64H112M76 80H124M76 122H124M76 138H106" stroke="{rule}" stroke-width="6"/>
<path d="M42 62V44A10 10 0 0 1 52 34H66M134 34H148A10 10 0 0 1 158 44V62M158 138V156A10 10 0 0 1 148 166H134M66 166H52A10 10 0 0 1 42 156V138" stroke="{accent}" stroke-width="10"/>
<path d="M44 101H156" stroke="{accent}" stroke-width="7"/>''',
    '<g transform="translate(100 101) scale(.85)">$_note</g>',
  ),
  Illustration.cards: (
    '''$_blob
<rect x="50" y="58" width="78" height="102" rx="12" transform="rotate(-13 89 109)" fill="{deep}"/>
<rect x="60" y="50" width="78" height="102" rx="12" transform="rotate(-3 99 101)" fill="{back}"/>
<g transform="rotate(8 112 98)"><rect x="73" y="46" width="78" height="104" rx="12" fill="{sheet}"/><path d="M90 122H134M98 134H126" stroke="{rule}" stroke-width="5"/></g>''',
    '<g transform="translate(115 84) rotate(8) scale(1.15)">$_note</g>',
  ),
  Illustration.counter: (
    '''$_blob
<circle cx="100" cy="104" r="58" fill="{sheet}"/>
<path d="M100 46A58 58 0 1 1 46 83" stroke="{accent}" stroke-width="13"/>
<circle cx="100" cy="104" r="36" fill="{accent}"/>
<path d="M100 88V120M84 104H116" stroke="{sheet}" stroke-width="9"/>''',
    '<g transform="translate(66 54) scale(.72)">$_note</g>',
  ),
  Illustration.alarm: (
    '''$_blob
<path d="M46 74A24 24 0 0 1 80 46M120 46A24 24 0 0 1 154 74" stroke="{deep}" stroke-width="15"/>
<path d="M68 148L56 164M132 148L144 164" stroke="{deep}" stroke-width="10"/>
<circle cx="100" cy="106" r="49" fill="{sheet}" stroke="{accent}" stroke-width="14"/>
<path d="M100 82V108L118 119" stroke="{ink}" stroke-width="8"/>''',
    '<g transform="translate(100 38) scale(.62)">$_note</g>',
  ),
  Illustration.folders: (
    '''$_blob
<path d="M36 70A9 9 0 0 1 45 61H76L87 73H135A9 9 0 0 1 144 82V132A9 9 0 0 1 135 141H45A9 9 0 0 1 36 132Z" fill="{accent}"/>
<path d="M36 90H144V132A9 9 0 0 1 135 141H45A9 9 0 0 1 36 132Z" fill="{deep}"/>
<g transform="rotate(-12 134 134)"><path d="M100 116A7 7 0 0 1 107 109H147L168 134L147 159H107A7 7 0 0 1 100 152Z" fill="{sheet}"/><circle cx="148" cy="134" r="6" fill="{accent}"/><path d="M112 127H132M112 140H126" stroke="{rule}" stroke-width="5"/></g>''',
    '<g transform="translate(108 50)">$_note</g>',
  ),
  Illustration.privacy: (
    '''$_blob
<path d="M70 88V70A30 30 0 0 1 130 70V88" stroke="{deep}" stroke-width="14"/>
<rect x="50" y="82" width="100" height="78" rx="18" fill="{accent}"/>
<path d="M100 120V142" stroke="{sheet}" stroke-width="10"/>''',
    '<g transform="translate(100 114) scale(.78)">$_note</g>',
  ),
  Illustration.archive: (
    '''$_blob
<path d="M48 82H152V144A12 12 0 0 1 140 156H60A12 12 0 0 1 48 144Z" fill="{accent}"/>
<path d="M48 82H152V94H48Z" fill="{deep}"/>
<rect x="38" y="60" width="124" height="28" rx="9" fill="{deep}"/>
<g transform="translate(77 95) scale(.48)"><path d="$_noon" fill="{sheet}"/></g>''',
    '<g transform="translate(101 109) scale(.4)">$_note</g>',
  ),
  Illustration.reminders: (
    '''$_blob
<path d="M100 34V44" stroke="{deep}" stroke-width="12"/>
<path d="M58 132C64 120 62 108 62 90A38 38 0 0 1 138 90C138 108 136 120 142 132Z" fill="{accent}"/>
<rect x="46" y="126" width="108" height="16" rx="8" fill="{deep}"/>
<path d="M36 70C38 58 43 49 51 42M164 70C162 58 157 49 149 42" stroke="{accent}" stroke-width="8"/>''',
    '<g transform="translate(100 155) scale(.62)">$_note</g>',
  ),
};
