/// What a person might say, and what must (and must not) come out of it.
/// Recorded on Saturday 19 December 2026 at 14:30.
class Want {
  const Want(this.words, this.types, {this.date, this.minute, this.list});

  /// Every one of these must be in the entry's quote.
  final String words;

  /// Acceptable types; the first is the ideal one.
  final String types;
  final String? date;
  final int? minute;
  final int? list;
}

class Case {
  const Case(this.lang, this.said, this.want);
  final String lang;
  final String said;
  final List<Want> want;
}

const organizerCases = <Case>[
  // ---- nothing to keep
  Case('en', 'hey how are you doing today I hope you are fine', []),
  Case('en', 'one two three testing testing can you hear me', []),
  Case('ar', 'إزيك عامل إيه النهارده يارب تكون بخير', []),
  Case('ar', 'امبارح رحت مع صحابي السينما والفيلم كان حلو أوي', []),
  Case('mix', 'ok ok تمام يا معلم see you', []),
  Case('en', 'I was walking and then the and it was like you know the thing', []),

  // ---- one thing
  Case('eg', 'كمان ٣ أيام لازم أسلم المشروع', [Want('أسلم المشروع', 'task', date: '2026-12-22')]),
  Case('eg', 'فكرني أكلم ماما بكرة الساعة ٥ العصر', [Want('أكلم ماما', 'reminder', date: '2026-12-20', minute: 1020)]),
  Case('eg', 'عندي معاد دكتور سنان يوم الخميس الجاي الساعة ٨ بالليل', [
    Want('دكتور سنان', 'event', date: '2026-12-24', minute: 1200),
  ]),
  Case('eg', 'عايز أشتري عيش ولبن وبيض', [Want('عيش', 'shopping', list: 3)]),
  Case('msa', 'يجب أن أقدم التقرير إلى المدير قبل يوم الأحد', [Want('التقرير', 'task', date: '2026-12-20')]),
  Case('msa', 'فكرة تطبيق يساعد الطلاب على تنظيم وقتهم', [Want('تطبيق', 'idea note')]),
  Case('en', 'Remind me to take my medicine in two hours', [
    Want('take my medicine', 'reminder', date: '2026-12-19', minute: 990),
  ]),
  Case('en', 'team meeting next Monday at 10 am', [Want('meeting', 'event', date: '2026-12-21', minute: 600)]),
  Case('en', 'the wifi password at the office is blue horse 42', [Want('password', 'note')]),
  Case('en', 'I think I have been spending too much time on my phone lately', [Want('spending', 'note idea')]),
  Case('az', 'lazem a5alas el report bokra', [Want('a5alas el report', 'task', date: '2026-12-20')]),
  Case('az', 'fakarny ashtry dawa kaman 3 ayam', [Want('ashtry dawa', 'reminder shopping', date: '2026-12-22')]),
  Case('mix', 'عندي meeting مع الـ client بكرة at 3 pm', [Want('meeting', 'event', date: '2026-12-20', minute: 900)]),

  // ---- several things
  Case(
    'en',
    'I need to finish my Flutter project tomorrow, buy groceries on Friday, and I also want to remember this idea for a new application.',
    [
      Want('Flutter project', 'task', date: '2026-12-20'),
      Want('groceries', 'task shopping', date: '2026-12-25'),
      Want('application', 'idea note'),
    ],
  ),
  Case('eg', 'بكرة لازم أروح البنك وبعدين أعدي على ماما وكمان عايز أجيب هدية لأختي عشان عيد ميلادها يوم الجمعة', [
    Want('البنك', 'task', date: '2026-12-20'),
    Want('ماما', 'task event', date: '2026-12-20'),
    Want('هدية', 'task shopping', date: '2026-12-25'),
  ]),
  Case(
    'eg',
    'النهارده هخلص تصميم الصفحة الرئيسية، وبعد بكرة هبعت الفاتورة للعميل، وجتلي فكرة أعمل قناة يوتيوب عن البرمجة',
    [
      Want('تصميم', 'task', date: '2026-12-19'),
      Want('الفاتورة', 'task', date: '2026-12-21'),
      Want('يوتيوب', 'idea note'),
    ],
  ),
  Case('mix', 'لازم أعمل review للـ pull request بتاع أحمد النهارده وبعدين أحضر الـ presentation بتاعت يوم الاتنين', [
    Want('pull request', 'task', date: '2026-12-19'),
    Want('presentation', 'task event', date: '2026-12-21'),
  ]),
  Case('msa', 'علي أن أدفع فاتورة الكهرباء قبل آخر الشهر وأن أحجز تذكرة السفر الأسبوع القادم', [
    Want('الكهرباء', 'task', date: '2026-12-31'),
    Want('تذكرة', 'task'),
  ]),
  Case(
    'en',
    'So yesterday was crazy, I went to the mall and met Karim. Anyway, I must renew my passport by the end of the month, it is really important.',
    [Want('passport', 'task', date: '2026-12-31')],
  ),
  Case('en', 'for the birthday party I need to book the place, order the cake and send the invitations', [
    Want('book the place', 'task'),
  ]),

  // ---- recognition mistakes
  Case('eg', 'لازم اخلص المشروه بتاع الفلاتر بكره وابعته لي الدكتور', [Want('المشروه', 'task', date: '2026-12-20')]),
  Case('en', 'I need too call the dent is tomorrow morning', [Want('call', 'task', date: '2026-12-20')]),
  Case('eg', 'المفروض إن أنا يعني كنت هقول إن', []),

  // ---- long
  Case(
    'en',
    'Okay so let me think out loud for a minute. The new kitchen is taking longer than expected and the contractor says the tiles will arrive on the 28th. I have to transfer 5000 pounds to him before Thursday. Also my sister Mona is visiting on December 30th so I should clean the guest room before that. And I had this thought that we could turn the balcony into a small garden with herbs and tomatoes. Oh and remind me to call the insurance company tomorrow at 11 am.',
    [
      Want('tiles', 'event note task', date: '2026-12-28'),
      Want('transfer', 'task', date: '2026-12-24'),
      Want('Mona', 'event task note', date: '2026-12-30'),
      Want('garden', 'idea note'),
      Want('insurance', 'reminder', date: '2026-12-20', minute: 660),
    ],
  ),
  Case(
    'eg',
    'بص يا سيدي أنا كنت بفكر في موضوع الشغل الجديد. الأول لازم أحدث السي في بتاعي قبل يوم التلات. وبعدين عندي مقابلة يوم الأربع الساعة ١١ الصبح مع شركة في المعادي. وكمان لازم أكوي القميص الأبيض. وفي فكرة إني أعمل بورتفوليو أونلاين يعرض كل المشاريع. وآخر حاجة فكرني أجدد اشتراك الجيم أول الشهر.',
    [
      Want('السي في', 'task', date: '2026-12-22'),
      Want('مقابلة', 'event', date: '2026-12-23', minute: 660),
      Want('القميص', 'task'),
      Want('بورتفوليو', 'idea note task'),
      Want('الجيم', 'reminder', date: '2027-01-01'),
    ],
  ),
];
