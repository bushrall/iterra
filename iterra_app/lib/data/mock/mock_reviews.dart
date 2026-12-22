import '../../core/l10n/localized_text.dart';
import '../models/review.dart';

/// Reviews shown on public profiles. Every review is tied to the handover
/// record it came from, and its author really took part in that exchange
/// (see the transaction ledger in mock_activity.dart for my own records).
const mockReviews = <Review>[
  // ── About me (Meriem A.), from people I exchanged with ──
  Review(
    authorId: 'u4',
    subjectId: 'me',
    stars: 5,
    date: '28.11.26',
    handoverNo: 193,
    itemLabel: LocalizedText('Hooded biker jacket', 'Blouson motard à capuche', 'جاكيت جلدي بقلنسوة'),
    text: LocalizedText('Exactly as described, she even brought a bag for it. Smooth handover at Didouche.',
        'Exactement comme décrit, elle avait même prévu un sac. Remise fluide à Didouche.',
        'كما في الوصف تمامًا، وأحضرت له كيسًا أيضًا. تسليم سلس في ديدوش.'),
  ),
  Review(
    authorId: 'u7',
    subjectId: 'me',
    stars: 5,
    date: '17.11.26',
    handoverNo: 171,
    itemLabel: LocalizedText('Console + controller, white', 'Console + manette, blanche', 'جهاز ألعاب مع يد تحكم، أبيض'),
    text: LocalizedText('On time, friendly, fair price.', 'À l’heure, sympa, prix juste.', 'في الموعد، لطيفة، وسعر عادل.'),
  ),
  Review(
    authorId: 'u9',
    subjectId: 'me',
    stars: 4,
    date: '30.10.26',
    handoverNo: 149,
    itemLabel: LocalizedText('Brass cuff bracelet', 'Bracelet jonc en laiton', 'سوار نحاسي'),
    text: LocalizedText('Clear messages and paid on the spot. Ten minutes late, but she warned me.',
        'Messages clairs et paiement sur place. Dix minutes de retard, mais elle a prévenu.',
        'رسائل واضحة ودفعت فورًا. تأخرت عشر دقائق لكنها أخبرتني.'),
  ),

  // ── My reviews of the people I exchanged with ──
  Review(
    authorId: 'me',
    subjectId: 'u4',
    stars: 5,
    date: '28.11.26',
    handoverNo: 193,
    itemLabel: LocalizedText('Hooded biker jacket', 'Blouson motard à capuche', 'جاكيت جلدي بقلنسوة'),
    text: LocalizedText('Quick and polite, paid in full at the meeting.', 'Rapide et poli, a tout payé au rendez-vous.', 'سريع ومهذب، دفع المبلغ كاملًا عند اللقاء.'),
  ),
  Review(
    authorId: 'me',
    subjectId: 'u7',
    stars: 5,
    date: '09.11.26',
    handoverNo: 160,
    itemLabel: LocalizedText('Straight chinos, W32', 'Chino droit, W32', 'سروال شينو مستقيم W32'),
    text: LocalizedText('Fits perfectly, honest about the fading.', 'Taille parfaite, honnête sur l’usure.', 'المقاس مثالي، وكان صادقًا بشأن البهتان.'),
  ),
  Review(
    authorId: 'me',
    subjectId: 'u9',
    stars: 4,
    date: '30.10.26',
    handoverNo: 149,
    itemLabel: LocalizedText('Brass cuff bracelet', 'Bracelet jonc en laiton', 'سوار نحاسي'),
    text: LocalizedText('Lovely piece, the meeting point was a bit far.', 'Très joli, le lieu de rendez-vous était un peu loin.', 'قطعة جميلة، ومكان اللقاء كان بعيدًا قليلًا.'),
  ),

  // ── Between other members ──
  Review(
    authorId: 'u11',
    subjectId: 'u1',
    stars: 5,
    date: '26.11.26',
    handoverNo: 187,
    itemLabel: LocalizedText('Wool cardigan', 'Gilet en laine', 'سترة صوف'),
    text: LocalizedText('Answered every question, item as in the photos.', 'A répondu à tout, article conforme aux photos.', 'أجابت عن كل الأسئلة، والقطعة كما في الصور.'),
  ),
  Review(
    authorId: 'u5',
    subjectId: 'u2',
    stars: 5,
    date: '19.11.26',
    handoverNo: 176,
    itemLabel: LocalizedText('Table lamp', 'Lampe de table', 'مصباح طاولة'),
    text: LocalizedText('Very well packed, friendly handover.', 'Très bien emballé, remise sympathique.', 'تغليف ممتاز وتسليم ودود.'),
  ),
  Review(
    authorId: 'u7',
    subjectId: 'u3',
    stars: 5,
    date: '14.11.26',
    handoverNo: 168,
    itemLabel: LocalizedText('Camera lens 50 mm', 'Objectif 50 mm', 'عدسة كاميرا 50 مم'),
    text: LocalizedText('Tested everything with me before paying.', 'A tout testé avec moi avant le paiement.', 'جرّب كل شيء معي قبل الدفع.'),
  ),
  Review(
    authorId: 'u1',
    subjectId: 'u5',
    stars: 4,
    date: '07.11.26',
    handoverNo: 157,
    itemLabel: LocalizedText('Canvas tote', 'Cabas en toile', 'حقيبة قماشية'),
    text: LocalizedText('Good condition, small stain mentioned in the listing.', 'Bon état, petite tache signalée dans l’annonce.', 'بحالة جيدة، والبقعة الصغيرة مذكورة في الإعلان.'),
  ),
  Review(
    authorId: 'u2',
    subjectId: 'u6',
    stars: 5,
    date: '02.11.26',
    handoverNo: 151,
    itemLabel: LocalizedText('Silver ring', 'Bague en argent', 'خاتم فضة'),
    text: LocalizedText('Kind and on time.', 'Gentille et à l’heure.', 'لطيفة وفي الموعد.'),
  ),
  Review(
    authorId: 'u3',
    subjectId: 'u8',
    stars: 4,
    date: '25.10.26',
    handoverNo: 141,
    itemLabel: LocalizedText('USB-C charger', 'Chargeur USB-C', 'شاحن USB-C'),
    text: LocalizedText('Works fine, replied a little slowly.', 'Fonctionne bien, a répondu un peu lentement.', 'يعمل جيدًا، لكن الرد كان بطيئًا قليلًا.'),
  ),
  Review(
    authorId: 'u6',
    subjectId: 'u11',
    stars: 5,
    date: '21.10.26',
    handoverNo: 137,
    itemLabel: LocalizedText('Linen shirt', 'Chemise en lin', 'قميص كتان'),
    text: LocalizedText('Perfect, would buy from her again.', 'Parfait, je rachèterais chez elle.', 'ممتاز، سأشتري منها مجددًا.'),
  ),
];
