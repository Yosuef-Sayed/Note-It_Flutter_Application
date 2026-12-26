import 'organizer_cases.dart';

/// Sentences written after the prompt, the rules and the models were chosen,
/// and never used to change them. Recorded on Saturday 19 December 2026 at
/// 14:30, like the others.
const heldoutCases = <Case>[
  // ---- nothing to keep
  Case('en', 'yeah no I get it that makes total sense haha', []),
  Case('en', 'the match last night was boring and we lost anyway', []),
  Case('eg', 'أيوه أيوه تمام خلاص ماشي يا باشا', []),
  Case('eg', 'الجو النهارده برد أوي والدنيا زحمة', []),
  Case('mix', 'هاهاها nice one يا كريم', []),

  // ---- one thing
  Case('en', 'dentist appointment on January 5th at 4:30 pm', [
    Want('dentist', 'event', date: '2027-01-05', minute: 990),
  ]),
  Case('en', 'pay the rent before the first of January', [Want('pay the rent', 'task', date: '2027-01-01')]),
  Case('en', 'remind me tonight at nine to put the bins out', [
    Want('bins', 'reminder', date: '2026-12-19', minute: 1260),
  ]),
  Case('en', 'get batteries, tape and light bulbs from the store', [Want('batteries', 'shopping', list: 3)]),
  Case('en', 'what if the app could read handwriting and turn it into tasks', [Want('handwriting', 'idea note')]),
  Case('en', 'the parking spot is level three number 118', [Want('parking', 'note')]),
  Case('eg', 'فكريني أجدد الباسبور بعد أسبوع', [Want('أجدد الباسبور', 'reminder', date: '2026-12-26')]),
  Case('eg', 'محتاج أجيب رز ومكرونة وزيت وسكر من السوبر ماركت', [Want('رز', 'shopping', list: 4)]),
  Case('eg', 'فرح ابن عمي يوم الجمعة الجاية الساعة ٧ بالليل', [Want('فرح', 'event', date: '2026-12-25', minute: 1140)]),
  Case('eg', 'لازم أبعت السي في للشركة النهارده', [Want('السي في', 'task', date: '2026-12-19')]),
  Case('eg', 'رقم شقة خالتي ١٤ الدور التالت', [Want('خالتي', 'note')]),
  Case('eg', 'بفكر أعمل بودكاست عن تاريخ مصر', [Want('بودكاست', 'idea note')]),
  Case('msa', 'سأسافر إلى الإسكندرية بعد غد', [Want('الإسكندرية', 'event task note', date: '2026-12-21')]),
  Case('msa', 'ذكرني بالاتصال بالبنك غدا الساعة العاشرة صباحا', [
    Want('البنك', 'reminder', date: '2026-12-20', minute: 600),
  ]),
  Case('az', '3andy ma3ad ma3 el doctor bokra el sa3a 6', [Want('doctor', 'event', date: '2026-12-20')]),
  Case('az', 'lazem adfa3 el fatora kaman yomen', [Want('adfa3 el fatora', 'task', date: '2026-12-21')]),
  Case('mix', 'لازم أعمل backup للـ database يوم الأربع', [Want('backup', 'task', date: '2026-12-23')]),
  Case('mix', 'remind me أكلم الـ designer بكرة الصبح', [Want('designer', 'reminder', date: '2026-12-20')]),

  // ---- several things
  Case(
    'en',
    'tomorrow I have to drop the car at the garage and pick up the suit, and on Tuesday there is a parents meeting at 6 pm',
    [
      Want('garage', 'task', date: '2026-12-20'),
      Want('suit', 'task', date: '2026-12-20'),
      Want('parents meeting', 'event', date: '2026-12-22', minute: 1080),
    ],
  ),
  Case(
    'en',
    'I should email Sara the contract, also Netflix goes up to 12 dollars next month, and remind me in three days to water the plants',
    [Want('contract', 'task'), Want('Netflix', 'note'), Want('plants', 'reminder', date: '2026-12-22')],
  ),
  Case('eg', 'بكرة عندي امتحان فيزيا الساعة ٩ الصبح وبعد الامتحان هقابل محمود وعايز أفتكر أرجعله الكتاب', [
    Want('امتحان فيزيا', 'event', date: '2026-12-20', minute: 540),
    Want('محمود', 'event task', date: '2026-12-20'),
    Want('الكتاب', 'task reminder'),
  ]),
  Case('eg', 'العربية محتاجة تغيير زيت الأسبوع الجاي وكمان لازم أدفع قسط الجامعة قبل يوم التلات', [
    Want('زيت', 'task'),
    Want('قسط الجامعة', 'task', date: '2026-12-22'),
  ]),
  Case('mix', 'عندي deadline يوم الخميس للـ assignment وبعدين هبدأ في الـ graduation project من أول الشهر', [
    Want('assignment', 'task', date: '2026-12-24'),
    Want('graduation project', 'task event', date: '2027-01-01'),
  ]),
  Case('msa', 'يجب أن أشتري هدية لأمي يوم الاثنين، ولدي اجتماع مع الفريق يوم الأربعاء الساعة الثانية ظهرا', [
    Want('هدية', 'task shopping', date: '2026-12-21'),
    Want('اجتماع', 'event', date: '2026-12-23', minute: 840),
  ]),

  // ---- recognition mistakes
  Case('en', 'I have two by a gift for my brother on Monday', [Want('gift', 'task shopping', date: '2026-12-21')]),
  Case('eg', 'فكرني ادفع فتورة النت يوم الحد', [Want('النت', 'reminder', date: '2026-12-20')]),
  Case('en', 'and then the uh so we were gonna the thing with the', []),
];
