import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';

/// Original line-art illustrations for empty states. Colors are injected
/// from the active theme so they adapt to light/dark and the accent.
enum Illustration { notes, tasks, routines, files, search, models, trash, calendar, sync }

class IllustrationView extends StatelessWidget {
  const IllustrationView(this.kind, {super.key, this.size = 160});
  final Illustration kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    final svg = _svgs[kind]!
        .replaceAll('{ink}', hex(t.ink))
        .replaceAll('{soft}', hex(t.inkFaint))
        .replaceAll('{paper}', hex(t.raised))
        .replaceAll('{sunken}', hex(t.sunken))
        .replaceAll('{accent}', hex(t.accent));
    return ExcludeSemantics(
      child: SvgPicture.string(svg, width: size, height: size),
    );
  }
}

const _frame =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" fill="none" stroke-linecap="round" stroke-linejoin="round">';

const _svgs = <Illustration, String>{
  Illustration.notes: '''$_frame
  <ellipse cx="100" cy="176" rx="58" ry="7" fill="{sunken}"/>
  <path d="M56 38h68l24 24v100a6 6 0 0 1-6 6H56a6 6 0 0 1-6-6V44a6 6 0 0 1 6-6z" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <path d="M124 38v18a6 6 0 0 0 6 6h18" stroke="{ink}" stroke-width="3"/>
  <path d="M68 86h46" stroke="{accent}" stroke-width="9" opacity=".35"/>
  <path d="M68 84h50M68 104h64M68 122h40M68 140h56" stroke="{soft}" stroke-width="3"/>
  <path d="M150 112l18-18 8 8-18 18-11 3z" fill="{accent}" stroke="{ink}" stroke-width="3"/>
  <path d="M38 52v10M33 57h10" stroke="{accent}" stroke-width="3"/>
</svg>''',
  Illustration.tasks: '''$_frame
  <ellipse cx="100" cy="176" rx="60" ry="7" fill="{sunken}"/>
  <rect x="48" y="34" width="104" height="134" rx="14" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <circle cx="72" cy="70" r="9" fill="{accent}" stroke="{ink}" stroke-width="3"/>
  <path d="M68 70l3 3 6-6" stroke="#fff" stroke-width="3"/>
  <path d="M90 70h44" stroke="{soft}" stroke-width="3"/>
  <circle cx="72" cy="102" r="9" stroke="{ink}" stroke-width="3"/>
  <path d="M90 102h36" stroke="{soft}" stroke-width="3"/>
  <circle cx="72" cy="134" r="9" stroke="{ink}" stroke-width="3"/>
  <path d="M90 134h28" stroke="{soft}" stroke-width="3"/>
  <path d="M160 40l4 10 10 4-10 4-4 10-4-10-10-4 10-4z" fill="{accent}"/>
</svg>''',
  Illustration.routines: '''$_frame
  <ellipse cx="100" cy="176" rx="56" ry="7" fill="{sunken}"/>
  <circle cx="100" cy="98" r="54" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <path d="M100 62a36 36 0 1 1-33 22" stroke="{accent}" stroke-width="7"/>
  <path d="M60 74l7 10 11-6" stroke="{accent}" stroke-width="5"/>
  <path d="M100 80v20l13 9" stroke="{ink}" stroke-width="4"/>
  <path d="M152 46l3 7 7 3-7 3-3 7-3-7-7-3 7-3z" fill="{accent}"/>
</svg>''',
  Illustration.files: '''$_frame
  <ellipse cx="100" cy="176" rx="60" ry="7" fill="{sunken}"/>
  <rect x="62" y="40" width="84" height="110" rx="10" fill="{sunken}" stroke="{ink}" stroke-width="3" transform="rotate(8 104 95)"/>
  <rect x="52" y="48" width="84" height="112" rx="10" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <rect x="64" y="62" width="60" height="40" rx="6" fill="{accent}" opacity=".25"/>
  <circle cx="80" cy="76" r="6" fill="{accent}"/>
  <path d="M66 100l18-14 14 10 10-6 16 10" stroke="{ink}" stroke-width="3"/>
  <path d="M64 118h56M64 134h38" stroke="{soft}" stroke-width="3"/>
</svg>''',
  Illustration.search: '''$_frame
  <ellipse cx="100" cy="176" rx="54" ry="7" fill="{sunken}"/>
  <circle cx="90" cy="88" r="44" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <path d="M72 80h36M72 96h24" stroke="{soft}" stroke-width="3"/>
  <path d="M78 80h24" stroke="{accent}" stroke-width="9" opacity=".35"/>
  <path d="M122 120l30 30" stroke="{ink}" stroke-width="10"/>
  <path d="M122 120l30 30" stroke="{accent}" stroke-width="4"/>
</svg>''',
  Illustration.models: '''$_frame
  <ellipse cx="100" cy="176" rx="58" ry="7" fill="{sunken}"/>
  <rect x="58" y="56" width="84" height="84" rx="16" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <path d="M78 56V42M100 56V42M122 56V42M78 154v-14M100 154v-14M122 154v-14M58 78H44M58 100H44M58 122H44M156 78h-14M156 100h-14M156 122h-14" stroke="{ink}" stroke-width="3"/>
  <path d="M76 98c6-14 10 14 16 0s10-18 16 0 10 10 16-2" stroke="{accent}" stroke-width="5"/>
</svg>''',
  Illustration.trash: '''$_frame
  <ellipse cx="100" cy="176" rx="50" ry="7" fill="{sunken}"/>
  <path d="M64 62h72l-7 100a8 8 0 0 1-8 7H79a8 8 0 0 1-8-7z" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <path d="M54 62h92M86 62V50h28v12" stroke="{ink}" stroke-width="3"/>
  <path d="M88 86v58M112 86v58" stroke="{soft}" stroke-width="3"/>
  <path d="M146 40l3 7 7 3-7 3-3 7-3-7-7-3 7-3z" fill="{accent}"/>
</svg>''',
  Illustration.calendar: '''$_frame
  <ellipse cx="100" cy="176" rx="58" ry="7" fill="{sunken}"/>
  <rect x="44" y="48" width="112" height="116" rx="14" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <path d="M44 78h112" stroke="{ink}" stroke-width="3"/>
  <path d="M74 40v16M126 40v16" stroke="{ink}" stroke-width="4"/>
  <circle cx="120" cy="118" r="14" fill="{accent}" opacity=".3"/>
  <path d="M66 100h8M90 100h8M114 100h8M66 120h8M90 120h8M66 140h8M90 140h8M114 140h8" stroke="{soft}" stroke-width="4"/>
  <path d="M114 118l5 5 9-9" stroke="{ink}" stroke-width="3"/>
</svg>''',
  Illustration.sync: '''$_frame
  <ellipse cx="100" cy="176" rx="58" ry="7" fill="{sunken}"/>
  <path d="M60 126a28 28 0 0 1 4-56 38 38 0 0 1 72 6 25 25 0 0 1 4 50z" fill="{paper}" stroke="{ink}" stroke-width="3"/>
  <path d="M86 104a16 16 0 0 1 28-8M114 96v-10M114 96h-10" stroke="{accent}" stroke-width="4"/>
  <path d="M114 112a16 16 0 0 1-28 8M86 120v10M86 120h10" stroke="{accent}" stroke-width="4"/>
</svg>''',
};
